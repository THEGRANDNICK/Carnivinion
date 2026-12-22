import Foundation
import ImageIO
import SwiftUI
import Observation
import UIKit
import WidgetKit

/// Card pictures, box covers and icons, setup pieces and rulebook PDFs the user imported (web `PH` / IndexedDB "kr-photos"):
/// one file each under Application Support/Assets, named by its web key. Everything stays on the device.
@MainActor
@Observable
final class Assets {
    struct Report {
        var new = 0, updated = 0
        /// File name and the string key of the reason.
        var skipped: [(String, String)] = [], failed: [(String, String)] = []
        /// The backup's `carnivinion-games.json` and `carnivinion-custom.json`, by name, for the app model to take in.
        var backup: [String: Data] = [:]
    }

    private(set) var keys: Set<String> = []
    /// Raised on every picture stored or removed, also when one replaces another under the same key (the widget's emblems).
    private(set) var revision = 0
    /// Raised only when a box picture or box icon changes: the widget's emblems are drawn again only then.
    @ObservationIgnored private(set) var emblemRevision = 0
    @ObservationIgnored private var emblemsShared = -1
    private let directory: URL
    /// The pictures shown lately, already decoded and made small; the system empties it when memory runs short.
    private let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 120
        cache.totalCostLimit = 160 << 20   // bytes of decoded pixels
        return cache
    }()
    /// The longest side a picture is stored and shown at on the card sheet: sharp on a whole-screen sheet (HQ packs);
    /// the table and lists read it at half that (`thumb`), which ImageIO decodes cheaply.
    nonisolated static let side = 1400

    init(directory: URL = AppModel.defaultDirectory.appendingPathComponent("Assets", isDirectory: true)) {
        self.directory = directory
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        keys = Set(files.compactMap { Self.key(fromFile: $0) })
    }

    // MARK: reading

    func image(_ key: String) -> UIImage? {
        guard keys.contains(key), !key.hasPrefix("rule:") else { return nil }
        if let image = cache.object(forKey: key as NSString) { return image }
        guard let image = Self.decoded(url(key)) else { return nil }
        cache.setObject(image, forKey: key as NSString, cost: image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0)
        return image
    }

    /// A card's picture for the table: half as long as `image`, and read in the background. Until it is ready a
    /// plain paper sheet stands in, so a deal or a scroll never waits for a photo (owner's iPhone, 0.2.0, #79).
    func thumb(_ key: String) -> UIImage? {
        guard keys.contains(key), !key.hasPrefix("rule:") else { return nil }
        _ = ready   // read here, so the views that asked draw again once the pictures are in
        if let image = thumbs.object(forKey: key as NSString) { return image }
        if unreadable.contains(key) { return nil }   // drawn without a picture, not asked again on every redraw
        read(key, sharp: false)
        return Self.blank
    }

    /// The sharp picture for the card sheet, read in the background; nil until it is in, so the sheet shows the
    /// table's picture meanwhile and opens or flips at once (#79).
    func sharp(_ key: String) -> UIImage? {
        guard keys.contains(key), !key.hasPrefix("rule:") else { return nil }
        _ = ready
        if let image = cache.object(forKey: key as NSString) { return image }
        if !unreadable.contains(key) { read(key, sharp: true) }
        return nil
    }

    /// The catalog's picture grid, apart from the table's pictures: a thousand cards scrolled by must not push those out.
    private let grid: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 80 << 20   // about a hundred cards
        return cache
    }()

    /// The grid's picture if it was read lately.
    func gridCached(_ key: String) -> UIImage? { grid.object(forKey: key as NSString) }

    /// A card for the grid, read in the background. Each cell asks for its own and is cancelled when it scrolls away,
    /// so a fast scroll reads only the cards it stops at (`thumb` waits for its whole batch and redraws every asker).
    func gridPicture(_ key: String) async -> UIImage? {
        if let image = gridCached(key) { return image }
        guard keys.contains(key) else { return nil }
        let generation = generations[key, default: 0]
        guard let image = await Self.gridDecoded(url(key)), generations[key, default: 0] == generation else { return nil }
        grid.setObject(image, forKey: key as NSString, cost: image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0)
        return image
    }

    /// At most 560 pixels long (a third of a phone's width), the round corners drawn in: a clip on the view would be
    /// drawn offscreen for every card on every frame.
    private nonisolated static func gridDecoded(_ file: URL) async -> UIImage? {
        guard !Task.isCancelled, let image = decoded(file, side: 560) else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let rect = CGRect(origin: .zero, size: image.size)
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            UIBezierPath(roundedRect: rect, cornerRadius: min(rect.width, rect.height) * 0.05).addClip()
            image.draw(in: rect)
        }
    }

    /// Starts reading the table pictures of these cards, so they are there before the table is scrolled to them.
    func prefetch(_ keys: [String]) {
        for key in keys { _ = thumb(key) }
    }

    /// Reads the box icons and photos in the background at start, so the emblems on the table and the wheel do not
    /// decode them on the main thread (owner's iPhone 15: a third of a second on the first table, #79).
    func prefetchEmblems() {
        for key in keys where key.hasPrefix("icon:") || key.hasPrefix("box:") { _ = sharp(key) }
    }

    private func read(_ key: String, sharp: Bool) {
        let job = sharp ? "s:" + key : key
        guard decoding.insert(job).inserted else { return }
        let file = url(key), generation = generations[key, default: 0]
        Task.detached(priority: .userInitiated) {
            let image = Self.decoded(file, side: sharp ? Self.side : Self.side / 2)
            await self.took(image, for: key, sharp: sharp, generation: generation)
        }
    }

    private func took(_ image: UIImage?, for key: String, sharp: Bool, generation: Int) {
        // replaced or removed meanwhile: this picture is old, and the new one is read when it is asked for
        guard generations[key, default: 0] == generation else { return }
        decoding.remove(sharp ? "s:" + key : key)
        if image == nil { unreadable.insert(key) }
        if let image {
            (sharp ? cache : thumbs).setObject(image, forKey: key as NSString, cost: image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0)
        }
        if decoding.isEmpty || sharp { ready += 1 }   // one redraw for a whole deal, not one per card
    }

    /// Counts the batches of table pictures that came in.
    private var ready = 0
    @ObservationIgnored private var decoding: Set<String> = []
    @ObservationIgnored private var unreadable: Set<String> = []
    /// Counts the times a picture was replaced or removed, so a reading begun before is thrown away.
    @ObservationIgnored private var generations: [String: Int] = [:]
    /// Table pictures, apart from the sharp ones: a whole screen of the card list must not push them out.
    private let thumbs: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 900
        cache.totalCostLimit = 120 << 20
        return cache
    }()
    /// The stand-in while a picture is read: the card's paper colour.
    static let blank: UIImage = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 10, height: 14), format: format).image { context in
            UIColor(Theme.paper).setFill()
            context.fill(CGRect(x: 0, y: 0, width: 10, height: 14))
        }
    }()

    /// The picture read once, at most `side` pixels long and decoded now. A photo straight from the camera is
    /// 12 megapixels: kept whole and decoded lazily, every pile scrolled into view decoded it again, and the table
    /// stuttered on a phone (owner's iPhone 15, 2026-12-18).
    nonisolated static func decoded(_ url: URL, side: Int = side) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: side,
                  kCGImageSourceShouldCacheImmediately: true,
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// The player's picture of a mat or token on the table (`exile`, `trash` …), from the `setup:` pictures.
    func setupImage(_ piece: String) -> UIImage? { SetupPhoto.key(for: piece, in: keys).flatMap(image) }

    func url(_ key: String) -> URL {
        // "-" stays: Foundation writes "%2D" as "-" on disk but reads "%2D" literally, so Will-o'-Wisp was never found
        let name = key.addingPercentEncoding(withAllowedCharacters: Self.fileCharacters) ?? key
        return directory.appendingPathComponent(name + (key.hasPrefix("rule:") ? ".pdf" : ".jpg"))
    }

    private static let fileCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))

    private static func key(fromFile name: String) -> String? {
        guard let dot = name.range(of: ".", options: .backwards) else { return nil }
        return String(name[..<dot.lowerBound]).removingPercentEncoding
    }

    /// Editions to try for a box's cover or rulebook: the ones owned first, newest first (web `prefEds`).
    static func editions(owned: Set<String>?) -> [String] {
        let own = ["2", "1"].filter { owned?.contains($0) ?? false }
        return own + ["2", "u", "1"].filter { !own.contains($0) }
    }

    /// The box icon from the asset bundle, newest edition first, a combined one last (web `assetFor('icon', …)`).
    func icon(box: String) -> UIImage? {
        let eds = Self.editions(owned: nil)
        return (eds.map { "icon:\(box):\($0)" } + eds.map { "icon:\(box):c\($0)" }).lazy.compactMap(image).first
    }

    func rulebooks(box: String) -> [String] {
        ["1", "2", "u"].filter { keys.contains("rule:\(box):\($0)") }
    }

    // MARK: writing

    /// A picture taken or picked for one card.
    func putPicture(_ data: Data, for key: String) async -> Bool {
        let file = url(key), directory = directory
        let saved = await Task.detached {
            guard let jpeg = Self.shrink(data, max: Self.side) else { return false }
            return Self.store(jpeg, at: file, in: directory)
        }.value
        if saved { stored([key]) }
        return saved
    }

    /// The card pictures, 720 px long (sharp on a medium widget; 300 before the HQ packs), into the app group for the
    /// Card widget (#36); removed ones go there too.
    /// `emblems` are the boxes' emblems as the table draws them from the player's pictures (PNG by box id), so the
    /// widget shows the same ones.
    /// The emblems the widget has are older than the box pictures.
    var emblemsStale: Bool { emblemsShared != emblemRevision }

    /// `emblems` nil keeps the emblems the widget has (no box picture changed since they were drawn).
    func shareWithWidget(_ folder: URL? = CardWidgetDeck.pictures, emblems: [String: Data]?) async {
        guard let folder else { return }
        if emblems != nil { emblemsShared = emblemRevision }
        let keepEmblems = emblems == nil
        let emblems = emblems ?? [:]
        let cards = keys.filter { !$0.contains(":") || $0.hasPrefix("custom:") }   // cards; boxes, icons, rulebooks carry a prefix
        let sources = Dictionary(uniqueKeysWithValues: cards.map { ($0, url($0)) })
        // low priority: after a pack, a thousand pictures are made small here, and the table must not wait for them
        let changed = await Task.detached(priority: .utility) { () -> Bool in
            let manager = FileManager.default
            try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
            var changed = false
            let there = Set((try? manager.contentsOfDirectory(atPath: folder.path)) ?? [])
            // copies made at 300 px before this marker existed are made again once, at 720 px
            let marker = "side-720", again = !there.contains(marker)
            for (key, source) in sources {
                let file = CardWidgetDeck.pictureFile(key, in: folder)
                let newer = (try? source.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let made = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                guard again || !there.contains(file.lastPathComponent) || newer > made,
                      let data = try? Data(contentsOf: source), let small = Self.shrink(data, max: 720) else { continue }
                changed = (try? small.write(to: file, options: .atomic)) != nil || changed
            }
            for (box, png) in emblems {
                let file = CardWidgetDeck.emblemFile(box, in: folder)
                guard (try? Data(contentsOf: file)) != png else { continue }
                changed = (try? png.write(to: file, options: .atomic)) != nil || changed
            }
            let wanted = Set([marker] + sources.keys.map { CardWidgetDeck.pictureFile($0, in: folder).lastPathComponent }
                             + emblems.keys.map { CardWidgetDeck.emblemFile($0, in: folder).lastPathComponent })
            for name in there.subtracting(wanted) where !(keepEmblems && name.hasPrefix("emblem%3A")) {
                try? manager.removeItem(at: folder.appendingPathComponent(name))
                changed = true
            }
            if again { manager.createFile(atPath: folder.appendingPathComponent(marker).path, contents: nil) }
            return changed
        }.value
        if changed { WidgetCenter.shared.reloadTimelines(ofKind: "card") }
    }

    func remove(_ key: String) {
        try? FileManager.default.removeItem(at: url(key))
        keys.remove(key)
        pending.remove(key)   // an import running now must not list it again
        revision += 1
        if key.hasPrefix("box:") || key.hasPrefix("icon:") { emblemRevision += 1 }
        cache.removeObject(forKey: key as NSString)
        thumbs.removeObject(forKey: key as NSString)
        grid.removeObject(forKey: key as NSString)
        decoding.remove(key)
        decoding.remove("s:" + key)
        unreadable.remove(key)
        generations[key, default: 0] += 1
    }

    private nonisolated static func store(_ data: Data, at file: URL, in directory: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
        } catch { return false }
        return true
    }

    private func stored(_ stored: Set<String>) {
        guard !stored.isEmpty else { return }
        keys.formUnion(stored)
        revision += 1
        if stored.contains(where: { $0.hasPrefix("box:") || $0.hasPrefix("icon:") }) { emblemRevision += 1 }
        for key in stored {
            cache.removeObject(forKey: key as NSString)
            thumbs.removeObject(forKey: key as NSString)
            grid.removeObject(forKey: key as NSString)
            decoding.remove(key)
            decoding.remove("s:" + key)
            unreadable.remove(key)
            generations[key, default: 0] += 1
        }
    }

    /// Pictures an import stored but has not shown yet: a pack of a thousand pictures, imported while the table is in
    /// use, drew the whole table again for each one and the app stuttered for minutes (HQ packs, 2026-12-21).
    @ObservationIgnored private var pending: Set<String> = []
    @ObservationIgnored private var shown = ContinuousClock.now

    /// Shows what the import stored so far: at most once a second, and at its end.
    private func showPending(now: Bool = false) {
        guard now || ContinuousClock.now - shown > .seconds(1) else { return }
        stored(pending)
        pending = []
        shown = .now
    }

    /// Single files or .zip archives, like the web's "Import pictures & rules".
    func importFiles(_ urls: [URL], names: AssetNames) async -> Report {
        var report = Report()
        shown = .now
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            if url.pathExtension.lowercased() == "zip" {
                guard let zip = await Task.detached(operation: { ZipReader(url: url) }).value else {
                    report.failed.append((url.lastPathComponent, "rCorrupt"))
                    continue
                }
                for entry in zip.entries where !entry.name.hasSuffix("/") {
                    if entry.name.hasPrefix("/") || entry.name.split(separator: "/").contains("..") {
                        report.failed.append((entry.name, "rUnsafe"))
                    } else if let reason = AssetNames.systemReason(entry.name) {
                        if !reason.isEmpty { report.skipped.append((entry.name, reason)) } else {
                            report.backup[String(entry.name.split(separator: "/").last ?? "")] = zip.contents(of: entry)
                        }
                    } else {
                        await take(entry.name, names: names, into: &report) { zip.contents(of: entry) }
                    }
                }
            } else {
                await take(url.lastPathComponent, names: names, into: &report) { try? Data(contentsOf: url) }
            }
        }
        showPending(now: true)
        return report
    }

    /// Everything in one .zip like the web's "Save backup" (`exportPhotos`): pictures and rulebooks named by their key with ":"
    /// written as "~", and the given json files. Nil when it could not be written.
    func backup(_ files: [String: Data]) async -> URL? {
        let pictures = keys.sorted().map { key in
            (key.replacingOccurrences(of: ":", with: "~").replacingOccurrences(of: "[/\\\\*?\"<>|]", with: "-", options: .regularExpression)
                + (key.hasPrefix("rule:") ? ".pdf" : ".jpg"), url(key))
        }
        return await Task.detached {
            let out = FileManager.default.temporaryDirectory.appendingPathComponent("carnivinion-kartenfotos.zip")
            guard FileManager.default.createFile(atPath: out.path, contents: nil),
                  let handle = try? FileHandle(forWritingTo: out) else { return nil }
            defer { try? handle.close() }
            var failed = false
            var zip = ZipWriter { data in
                do { try handle.write(contentsOf: data) } catch { failed = true }
            }
            for (name, file) in pictures {
                if let data = try? Data(contentsOf: file) { zip.add(name, data) }
            }
            for (name, data) in files.sorted(by: { $0.key < $1.key }) { zip.add(name, data) }
            zip.finish()
            return failed ? nil : out
        }.value
    }

    private func take(_ name: String, names: AssetNames, into report: inout Report, read: @escaping @Sendable () -> Data?) async {
        guard case .asset(let kind, let keys) = names.classify(name) else {
            if case .skip(let reason) = names.classify(name) { report.skipped.append((name, reason)) }
            return
        }
        let files = keys.map(url), directory = directory
        // reading, shrinking and writing happen off the main thread, so a big pack doesn't freeze the screen
        let saved: [Bool]? = await Task.detached {
            guard let data = read() else { return nil }
            let size = kind == .cover ? 1200 : kind == .icon ? 256 : Self.side
            let pdf = data.prefix(5) == Data("%PDF-".utf8) ? data : nil
            let prepared = kind == .rule ? pdf : Self.shrink(data, max: size, png: kind == .icon)
            guard let prepared else { return nil }
            return files.map { Self.store(prepared, at: $0, in: directory) }
        }.value
        guard let saved else {
            report.failed.append((name, "rCorrupt"))
            return
        }
        for (key, ok) in zip(keys, saved) {
            if !ok {
                report.failed.append((name, "rStorage"))
                continue
            }
            if self.keys.contains(key) || pending.contains(key) { report.updated += 1 } else { report.new += 1 }
            pending.insert(key)
        }
        showPending()
    }

    /// Scales a picture down to `max` pixels on its long side, upright, as JPEG (web `shrink`);
    /// as PNG for box icons, so their see-through background stays see-through.
    nonisolated static func shrink(_ data: Data, max: Int, png: Bool = false) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: max]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let picture = UIImage(cgImage: image)
        return png ? picture.pngData() : picture.jpegData(compressionQuality: 0.82)
    }
}

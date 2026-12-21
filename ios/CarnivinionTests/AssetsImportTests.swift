import XCTest
@testable import Carnivinion

/// The import of a .zip like the Dominion asset bundle: pictures by card name, rulebooks, system files and bad entries.
@MainActor
final class AssetsImportTests: XCTestCase {
    func testZipImport() async throws {
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "assets-fixture", withExtension: "zip"))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let assets = Assets(directory: directory)

        let before = assets.revision
        let report = await assets.importFiles([fixture], names: AssetNames(data: CardData.load()))

        // the table is drawn again once for the archive, not once for each of its pictures (lag with HQ packs)
        XCTAssertEqual(assets.revision, before + 1)

        // Village.png (deflated) and then Dorf.png (stored) both land on Village; the PDF on Seaside 2nd edition
        XCTAssertEqual(assets.keys, ["Village", "rule:seaside:2"])
        XCTAssertEqual(report.new, 2)
        XCTAssertEqual(report.updated, 1)
        XCTAssertNotNil(assets.image("Village"))
        XCTAssertEqual(assets.rulebooks(box: "seaside"), ["2"])
        XCTAssertEqual(report.skipped.map(\.1).sorted(), ["rSystem", "rType"])
        XCTAssertEqual(Set(report.failed.map(\.1)), ["rUnsafe", "rCorrupt"])

        // stored files are found again on the next start
        XCTAssertEqual(Assets(directory: directory).keys, assets.keys)
        assets.remove("Village")
        XCTAssertNil(assets.image("Village"))
    }

    /// A picture whose name has a hyphen is read again (Will-o'-Wisp, City-state): its file keeps the "-", as the
    /// stored pictures on the phone are named, so the name the app looks for has it too.
    func testHyphenatedPictureIsFound() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let jpg = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 30)).jpegData(withCompressionQuality: 0.8) { ctx in
            UIColor.red.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 20, height: 30))
        }
        try jpg.write(to: directory.appendingPathComponent("Will-o%27-Wisp.jpg"))
        let assets = Assets(directory: directory)
        XCTAssertEqual(assets.keys, ["Will-o'-Wisp"])
        XCTAssertNotNil(assets.image("Will-o'-Wisp"))
    }

    /// The bundle's box icons are shown as the box emblem, and keep their see-through background (Nick's test).
    func testBoxIconIsFoundAndStaysTransparent() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathExtension("in").appendingPathComponent("icon_seaside_2nd_edition.png")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = 1
        let png = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40), format: format).pngData { ctx in
            UIColor.red.setFill()
            ctx.fill(CGRect(x: 10, y: 10, width: 20, height: 20))
        }
        try png.write(to: file)
        let assets = Assets(directory: directory)

        _ = await assets.importFiles([file], names: AssetNames(data: CardData.load()))

        let icon = try XCTUnwrap(assets.icon(box: "seaside"))
        let alpha = try XCTUnwrap(icon.cgImage?.alphaInfo)
        XCTAssertFalse([.none, .noneSkipFirst, .noneSkipLast].contains(alpha), "the icon lost its transparency")
        XCTAssertNil(assets.icon(box: "intrigue"))
    }
}

/// Broken or hostile archives are refused instead of crashing the app or exhausting memory.
final class ZipReaderTests: XCTestCase {
    private func le(_ value: Int, _ bytes: Int) -> [UInt8] { (0..<bytes).map { UInt8((value >> (8 * $0)) & 0xFF) } }

    /// An end record pointing at a central directory header that runs past the end of the file.
    func testTruncatedDirectoryIsRefused() {
        var bytes: [UInt8] = [0x50, 0x4B, 0x05, 0x06] + le(0, 4) + le(1, 2) + le(1, 2) + le(46, 4) + le(22, 4) + le(4, 2)
        bytes += [0x50, 0x4B, 0x01, 0x02]
        XCTAssertNil(ZipReader(data: Data(bytes)))
    }

    /// An entry that claims 4 GB is not unpacked.
    func testHugeEntryIsRefused() {
        let name = Array("Village.png".utf8)
        let local: [UInt8] = [0x50, 0x4B, 0x03, 0x04] + le(20, 2) + le(0, 2) + le(8, 2) + le(0, 8) + le(10, 4) + le(0xFFFF_FFFF, 4)
            + le(name.count, 2) + le(0, 2) + name + [UInt8](repeating: 0, count: 10)
        let central: [UInt8] = [0x50, 0x4B, 0x01, 0x02] + le(20, 2) + le(20, 2) + le(0, 2) + le(8, 2) + le(0, 8) + le(10, 4)
            + le(0xFFFF_FFFF, 4) + le(name.count, 2) + le(0, 6) + le(0, 2) + le(0, 4) + le(0, 4) + name
        let end: [UInt8] = [0x50, 0x4B, 0x05, 0x06] + le(0, 4) + le(1, 2) + le(1, 2) + le(central.count, 4) + le(local.count, 4) + le(0, 2)
        let zip = ZipReader(data: Data(local + central + end))
        XCTAssertEqual(zip?.entries.first?.name, "Village.png")
        XCTAssertNil(zip.flatMap { $0.contents(of: $0.entries[0]) })
    }
}

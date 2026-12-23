import SwiftUI
import XCTest
@testable import Carnivinion

/// Finished background downloads wait as <sha>/<name> until the app imports them.
final class PackDownloadsTests: XCTestCase {
    func testWaitingFilesAreFoundBySha() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? fm.removeItem(at: folder) }
        XCTAssertTrue(PackDownloads.waiting(in: folder).isEmpty)   // no folder yet
        // the same content under two names shares a sha: both wait
        for (sha, name) in [("b2", "seaside-2.zip"), ("a1", "common.zip"), ("a1", "copy.zip")] {
            let dir = folder.appending(path: sha)
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data([1]).write(to: dir.appending(path: name))
        }
        try fm.createDirectory(at: folder.appending(path: "c3"), withIntermediateDirectories: true)   // moved nothing in
        let found = PackDownloads.waiting(in: folder)
        XCTAssertEqual(found.map(\.sha), ["a1", "a1", "b2"])
        XCTAssertEqual(found.map(\.file.lastPathComponent), ["common.zip", "copy.zip", "seaside-2.zip"])
        XCTAssertEqual(PackDownloads.describe("a1", "common.zip"), "a1/common.zip")
    }
}

/// Loading the group's picture packs again after deleting, and what the player sees meanwhile (#122).
@MainActor
final class PackProgressTests: XCTestCase {
    func testDeletingAllPicturesOffersEveryPackAgain() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: .load(), directory: dir)
        model.settings.syncAssets = ["assets/seaside.zip": "a", "assets/arcana.zip": "b", "assets/rule_seaside.pdf": "c"]
        FriendsSync().forgetPictures(model)
        XCTAssertEqual(model.settings.syncAssets, ["assets/rule_seaside.pdf": "c"])   // rulebooks are not deleted
    }

    func testProgressNeverGoesBack() {
        var packs = PackProgress([.init(id: "a", name: "Seaside", size: 100), .init(id: "b", name: "Arcana", size: 300)])
        XCTAssertEqual(packs.packs.map(\.state), [.waiting, .waiting])
        packs.update("a", bytes: 60, arrived: false, done: false)
        packs.update("a", bytes: 5, arrived: false, done: false)   // iOS started the download over
        XCTAssertEqual(packs.packs[0].percent, 5)   // the pack says so (#131), the total stays
        XCTAssertEqual(packs.bytes, 60)
        XCTAssertEqual(packs.current?.name, "Seaside")
        packs.update("a", bytes: 5, arrived: true, done: false)
        XCTAssertEqual(packs.packs[0].state, .saving)
        packs.update("a", bytes: 0, arrived: false, done: false)   // its file is gone a moment before it counts as done
        XCTAssertEqual(packs.packs[0].state, .saving)
        packs.update("a", bytes: 0, arrived: false, done: true)
        XCTAssertEqual(packs.done, 1)
        XCTAssertEqual(packs.fraction, 0.25, accuracy: 0.001)
        packs.update("b", bytes: 0, arrived: false, done: true)   // also a pack never seen loading
        XCTAssertEqual(packs.fraction, 1, accuracy: 0.001)
        XCTAssertEqual(PackProgress([]).fraction, 0)
    }

    /// The bytes of a finished download are forgotten, or loading the same pack again would start at 100 %.
    func testASecondLoadStartsAtZero() throws {
        let downloads = PackDownloads(), url = try XCTUnwrap(URL(string: "https://example.com/seaside.zip"))
        let task = URLSession.shared.downloadTask(with: url)   // never started
        task.taskDescription = "a1/seaside.zip"
        downloads.urlSession(.shared, downloadTask: task, didWriteData: 5, totalBytesWritten: 5, totalBytesExpectedToWrite: 9)
        XCTAssertEqual(downloads.written, ["a1/seaside.zip": 5])
        downloads.urlSession(.shared, task: task, didCompleteWithError: URLError(.cancelled))
        XCTAssertEqual(downloads.written, [:])
    }

    /// Packs come from the host that can go on with an interrupted file; the API is the second try (#131).
    func testPackAddresses() throws {
        let raw = try FriendsSync.request("assets/my pack.zip", repo: "a/b", token: "x", raw: true)
        XCTAssertEqual(raw.url?.absoluteString, "https://raw.githubusercontent.com/a/b/HEAD/assets/my%20pack.zip")
        // without this the raw host cannot send the rest of a file either
        XCTAssertEqual(raw.value(forHTTPHeaderField: "Accept-Encoding"), "identity")
        let api = try XCTUnwrap(PackDownloads.fallback(raw))
        XCTAssertEqual(api.url?.absoluteString, "https://api.github.com/repos/a/b/contents/assets/my%20pack.zip")
        XCTAssertEqual(api.value(forHTTPHeaderField: "Authorization"), "Bearer x")
        XCTAssertNil(PackDownloads.fallback(api))   // no third address
    }

    func testWhatFollowsABrokenDownload() throws {
        let raw = try FriendsSync.request("assets/a.zip", repo: "a/b", token: "x", raw: true), api = try XCTUnwrap(PackDownloads.fallback(raw))
        func next(_ error: URLError?, _ tries: Int = 0, _ request: URLRequest? = nil) -> PackDownloads.Next {
            PackDownloads.next(after: error, tries: tries, request: request ?? raw)
        }
        let rest = Data([1, 2]), kept = [NSURLSessionDownloadTaskResumeData: rest]
        XCTAssertEqual(next(URLError(.networkConnectionLost, userInfo: kept)), .rest(rest))
        XCTAssertEqual(next(URLError(.networkConnectionLost)), .same)
        XCTAssertEqual(next(nil), .other(api))   // an answer, but not the file
        XCTAssertEqual(next(nil, 0, api), .giveUp)
        XCTAssertEqual(next(URLError(.networkConnectionLost), 3), .giveUp)
        XCTAssertEqual(next(URLError(.timedOut)), .giveUp)
        XCTAssertEqual(next(URLError(.cancelled, userInfo: kept)), .giveUp)   // the player's cancel
        let quit = [NSURLErrorBackgroundTaskCancelledReasonKey: NSURLErrorCancelledReasonUserForceQuitApplication,
                    NSURLSessionDownloadTaskResumeData: rest] as [String: Any]
        XCTAssertEqual(next(URLError(.cancelled, userInfo: quit)), .rest(rest))
    }

    /// `printf 'hello\n' | git hash-object --stdin` gives this sha.
    func testAPackIsCheckedAgainstGitHubsChecksum() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString), sha = "ce013625030ba8dba906f756967f9e9ca394464a"
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("hello\n".utf8).write(to: file)
        XCTAssertTrue(PackDownloads.verified(file, sha: sha))
        try Data("hellO\n".utf8).write(to: file)   // the same size, one letter off
        XCTAssertFalse(PackDownloads.verified(file, sha: sha))
        XCTAssertFalse(PackDownloads.verified(file.appendingPathExtension("gone"), sha: sha))
    }

    func testOnlyACompleteFileCounts() {
        XCTAssertTrue(PackDownloads.complete(10, expected: 10))
        XCTAssertFalse(PackDownloads.complete(9, expected: 10))
        XCTAssertTrue(PackDownloads.complete(9, expected: -1))   // started by an older version: size unknown
    }

    func testPackNames() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: .load(), directory: dir)
        XCTAssertEqual(model.packName("seaside-2.zip"), "Seaside 2")
        XCTAssertEqual(model.packName("cornucopia_guilds.zip"), model.boxName("cornucopia") + " + " + model.boxName("guilds"))
        XCTAssertEqual(model.packName("fan.zip"), "Fan")
    }

    /// A picture of the list for the design check: one pack done, one saving, two loading, the rest waiting.
    func testPackListPicture() throws {
        let mb = 1 << 20
        var packs = PackProgress(["Abenteuer", "Allgemeines", "Arcana", "Blütezeit", "Reiche Ernte + Die Gilden", "Seaside"].map {
            .init(id: $0, name: $0, size: 60 * mb)
        })
        packs.update("Abenteuer", bytes: 0, arrived: false, done: true)
        packs.update("Allgemeines", bytes: 0, arrived: true, done: false)
        packs.update("Arcana", bytes: 41 * mb, arrived: false, done: false)
        packs.update("Blütezeit", bytes: 7 * mb, arrived: false, done: false)
        let host = UIHostingController(rootView: PackList(packs: packs).background(Theme.surface))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)   // without a scene nothing is drawn
        window.frame = CGRect(x: 0, y: 0, width: 361, height: 320)
        window.rootViewController = host
        window.isHidden = false
        host.view.layoutIfNeeded()
        var drawn = false
        let picture = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            drawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        XCTAssertTrue(drawn, "the picture is empty")
        let attachment = XCTAttachment(image: picture)
        attachment.name = "pack-list"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

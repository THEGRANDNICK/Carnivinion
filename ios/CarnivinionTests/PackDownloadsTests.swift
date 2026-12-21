import XCTest
@testable import Carnivinion

/// Finished background downloads wait as <sha>/<name> until the app imports them.
final class PackDownloadsTests: XCTestCase {
    func testWaitingFilesAreFoundBySha() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? fm.removeItem(at: folder) }
        XCTAssertTrue(PackDownloads.waiting(in: folder).isEmpty)   // no folder yet
        for (sha, name) in [("b2", "seaside-2.zip"), ("a1", "common.zip")] {
            let dir = folder.appending(path: sha)
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data([1]).write(to: dir.appending(path: name))
        }
        try fm.createDirectory(at: folder.appending(path: "c3"), withIntermediateDirectories: true)   // moved nothing in
        let found = PackDownloads.waiting(in: folder)
        XCTAssertEqual(found.map(\.sha), ["a1", "b2"])
        XCTAssertEqual(found.map(\.file.lastPathComponent), ["common.zip", "seaside-2.zip"])
        XCTAssertEqual(PackDownloads.describe("a1", "common.zip"), "a1/common.zip")
    }
}

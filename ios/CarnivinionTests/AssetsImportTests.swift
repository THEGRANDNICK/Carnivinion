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

        let report = await assets.importFiles([fixture], names: AssetNames(data: CardData.load()))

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
}

import XCTest
import UIKit
@testable import Carnivinion

/// A camera-sized picture is read small and decoded once, so the table scrolls smoothly (#49).
final class AssetDecodeTests: XCTestCase {
    func testABigPhotoIsReadAtMostSidePixelsLong() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("big-\(UUID().uuidString).jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let big = UIGraphicsImageRenderer(size: CGSize(width: 3024, height: 4032), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 3024, height: 4032))
        }
        try XCTUnwrap(big.jpegData(compressionQuality: 0.5)).write(to: url)

        let image = try XCTUnwrap(Assets.decoded(url))
        let cg = try XCTUnwrap(image.cgImage)
        XCTAssertEqual(max(cg.width, cg.height), Assets.side)
        XCTAssertEqual(Double(cg.width) / Double(cg.height), 3024.0 / 4032.0, accuracy: 0.01, "kept in proportion")
    }

    func testASmallPictureStaysItsSize() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("small-\(UUID().uuidString).jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 400), format: format).image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 300, height: 400))
        }
        try XCTUnwrap(small.jpegData(compressionQuality: 0.5)).write(to: url)
        XCTAssertEqual(Assets.decoded(url)?.cgImage?.height, 400)
    }
}

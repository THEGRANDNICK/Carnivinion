import SwiftUI
import XCTest
@testable import Carnivinion

/// Crown and name are one group in the middle of the screen, at every text size (owner 2026-12-23).
@MainActor
final class SplashTests: XCTestCase {
    func testCrownAndNameAreCentredTogether() throws {
        for size in [DynamicTypeSize.xSmall, .large, .accessibility5] {
            let renderer = ImageRenderer(content: SplashView(done: {}, named: true).frame(width: 393, height: 852).dynamicTypeSize(size))
            renderer.scale = 3
            let image = try XCTUnwrap(renderer.uiImage)
            let attachment = XCTAttachment(image: image)
            attachment.name = "splash-\(size)"
            attachment.lifetime = .keepAlways
            add(attachment)

            let group = try drawn(XCTUnwrap(image.cgImage), rows: 0..<700 * 3)
            XCTAssertEqual(group.midX / 3, 393 / 2, accuracy: 1, "\(size)")
            XCTAssertEqual(group.midY / 3, 852 / 2, accuracy: 1, "\(size)")
            XCTAssertGreaterThan(group.height / 3, 150, "\(size): the name is missing")

            let version = try drawn(XCTUnwrap(image.cgImage), rows: 700 * 3..<852 * 3)
            XCTAssertEqual(version.midX / 3, 393 / 2, accuracy: 2, "\(size)")
            XCTAssertGreaterThan(version.height, 0, "\(size): the version is missing")
            XCTAssertLessThan(version.height / 3, 20, "\(size): the version is not small")
        }
    }

    /// The box around every pixel that differs from the sky in the corner.
    private func drawn(_ image: CGImage, rows: Range<Int>) throws -> CGRect {
        let width = image.width, height = image.height
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return try withExtendedLifetime(context) {
            let pixels = try XCTUnwrap(context.data).bindMemory(to: UInt8.self, capacity: width * height * 4)
            var minX = width, maxX = 0, minY = rows.upperBound, maxY = rows.lowerBound
            for y in rows {
                for x in 0..<width where (0..<3).contains(where: { abs(Int(pixels[(y * width + x) * 4 + $0]) - Int(pixels[$0])) > 40 }) {
                    minX = min(minX, x); maxX = max(maxX, x + 1)
                    minY = min(minY, y); maxY = max(maxY, y + 1)
                }
            }
            return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        }
    }
}

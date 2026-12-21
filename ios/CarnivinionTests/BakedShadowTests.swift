import XCTest
@testable import Carnivinion

/// The table's shadows are baked once into pictures (no offscreen pass per frame): the picture must hold a soft shadow.
@MainActor
final class BakedShadowTests: XCTestCase {
    private func alpha(_ image: UIImage, _ x: CGFloat, _ y: CGFloat) throws -> CGFloat {
        let cg = try XCTUnwrap(image.cgImage)
        var pixel: [UInt8] = [0, 0, 0, 0]
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: info))
        let scale = image.scale
        let width = CGFloat(cg.width), height = CGFloat(cg.height)
        context.draw(cg, in: CGRect(x: -x * scale, y: -(height - y * scale), width: width, height: height))
        return CGFloat(pixel[3]) / 255
    }

    func testShadowIsBakedAroundTheShape() throws {
        let baked = BakedShadow.baked(corner: 6, opacity: 0.4, radius: 5)
        let size = baked.image.size
        XCTAssertEqual(size.width, 6 * 2 + 2 + baked.margin * 2)
        // under the shape the shadow is dense, just outside it soft, at the picture's corner nothing
        // under the shape: the shadow's own density, no dark core (it would show below a card when set lower)
        let middle = try alpha(baked.image, size.width / 2, size.height / 2)
        XCTAssertGreaterThan(middle, 0.3)
        XCTAssertLessThan(middle, 0.5)
        let edge = try alpha(baked.image, baked.margin - 2, size.height / 2)
        XCTAssertGreaterThan(edge, 0.02)
        XCTAssertLessThan(edge, 0.4)
        XCTAssertLessThan(try alpha(baked.image, 0.5, 0.5), 0.02)
        // baked once
        XCTAssertTrue(BakedShadow.baked(corner: 6, opacity: 0.4, radius: 5).image === baked.image)
    }
}

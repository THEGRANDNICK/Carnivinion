import SwiftUI
import XCTest
@testable import Carnivinion

/// Numbers and symbols on cards without pictures sit in the middle: every digit alike, none hanging below its coin.
@MainActor
final class FiguresTests: XCTestCase {
    func testDigitsSitInTheMiddleOfTheirBadge() throws {
        for digit in 0...9 {
            let badge = Figures(text: "\(digit)", size: 16, relativeTo: .body)
                .foregroundStyle(.black).frame(width: 30, height: 30)
            let ink = try inkBox(badge) { $0 < 128 }
            XCTAssertEqual(ink.midY, 15, accuracy: 0.6, "\(digit) up or down")
            XCTAssertEqual(ink.midX, 15, accuracy: 0.8, "\(digit) left or right")   // the font's 1 leans 0.7 to the left
            XCTAssertEqual(ink.height, 9.6, accuracy: 0.5, "\(digit) is not of one height with the others")
        }
    }

    func testSymbolsAndTheirNumbersSitInTheMiddle() throws {
        let shields = ["Estate", "Duchy", "Province", "Colony", "Curse"], coins = ["Copper", "Silver", "Gold", "Platinum"]
        for tag in coins + shields + ["Potion", "Trash", "@mat:villagers"] {
            let ink = try inkBox(BaseSymbol(tag: tag).frame(width: 40, height: 40)) { $0 < 245 }
            XCTAssertEqual(ink.midX, 20, accuracy: 0.5, tag)
            XCTAssertEqual(ink.midY, 20, accuracy: 1, tag)
        }
        for tag in coins {   // the digit alone, inside the coin's inner ring
            let ring = CGRect(x: 11, y: 11, width: 18, height: 18)
            let digit = try inkBox(BaseSymbol(tag: tag).frame(width: 40, height: 40), in: ring) { $0 < 60 }
            XCTAssertEqual(digit.midX, 20, accuracy: 0.7, tag)
            XCTAssertEqual(digit.midY, 20, accuracy: 0.7, tag)
        }
    }

    /// The box around the pixels of a matching grey, in points.
    private func inkBox(_ view: some View, in area: CGRect? = nil, where matches: (UInt8) -> Bool) throws -> CGRect {
        let scale = 8
        let renderer = ImageRenderer(content: view)
        renderer.scale = CGFloat(scale)
        let image = try XCTUnwrap(renderer.cgImage)
        let width = image.width, height = image.height
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let pixels = try XCTUnwrap(context.data).bindMemory(to: UInt8.self, capacity: width * height)
        var box = CGRect.null
        for y in 0..<height {
            for x in 0..<width where matches(pixels[y * width + x]) {
                let pixel = CGRect(x: x, y: y, width: 1, height: 1).applying(.init(scaleX: 1 / CGFloat(scale), y: 1 / CGFloat(scale)))
                if area?.contains(pixel) ?? true { box = box.union(pixel) }
            }
        }
        return try withExtendedLifetime(context) { try XCTUnwrap(box.isNull ? nil : box) }
    }
}

import SwiftUI
import XCTest
@testable import Carnivinion

/// The card's picture in its sheet.
final class CardSheetTests: XCTestCase {
    /// A card of a pile (Potter) was drawn smaller than a card on its own (Scribe).
    @MainActor
    func testAPileCardIsAsLargeAsASingleCard() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: .load(), directory: dir)
        let assets = Assets(directory: dir.appendingPathComponent("Assets"))
        let green = UIGraphicsImageRenderer(size: CGSize(width: 250, height: 400)).jpegData(withCompressionQuality: 0.9) { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 250, height: 400))
        }
        var heights: [String: Int] = [:]
        for key in ["Scribe", "Potter"] {
            let saved = await assets.putPicture(green, for: key)
            XCTAssertTrue(saved)
            for _ in 0..<100 where assets.sharp(key) == nil { try await Task.sleep(for: .milliseconds(50)) }
            XCTAssertNotNil(assets.sharp(key))
            heights[key] = try pictureHeight(CardSheet(key: key).environment(model).environment(assets), name: key)
        }
        XCTAssertGreaterThan(model.data.flipItems("Potter", hasPicture: assets.keys.contains).count, 1)
        XCTAssertEqual(model.data.flipItems("Scribe", hasPicture: assets.keys.contains).count, 1)
        XCTAssertEqual(try XCTUnwrap(heights["Scribe"]), Int(CardSheet.pictureHeight), accuracy: 2)
        XCTAssertEqual(try XCTUnwrap(heights["Potter"]), Int(CardSheet.pictureHeight), accuracy: 2)
    }

    /// The green points down the middle of the sheet, on a screen as wide as an iPhone 15.
    @MainActor
    private func pictureHeight(_ sheet: some View, name: String) throws -> Int {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = UIHostingController(rootView: sheet)
        window.isHidden = false
        window.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let picture = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let attachment = XCTAttachment(image: picture)
        attachment.name = "card-sheet-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        var column = [UInt8](repeating: 0, count: 852 * 4)
        let context = try XCTUnwrap(CGContext(data: &column, width: 1, height: 852, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(try XCTUnwrap(picture.cgImage), in: CGRect(x: -196, y: 0, width: 393, height: 852))
        return stride(from: 0, to: column.count, by: 4).filter { column[$0] < 120 && column[$0 + 1] > 200 && column[$0 + 2] < 120 }.count
    }
}

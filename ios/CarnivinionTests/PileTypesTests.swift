import SwiftUI
import XCTest
@testable import Carnivinion

/// A card's types stay whole on the table at normal text sizes: one line for each, not broken inside ("Aktio-n") nor cut ("Akti…") (#126).
@MainActor
final class PileTypesTests: XCTestCase {
    override func tearDown() {
        Lang.chosen = ""
        super.tearDown()
    }

    func testTypesStayWhole() throws {
        for size in [DynamicTypeSize.large, .xxxLarge] {
            try check("Disciple", types: 2, width: 69, size)       // Aktion, Reisender on the smallest pile of an iPhone SE
            try check("Estate", types: 1, width: 69, size)         // Punkt beside the cost, not squeezed by the shield
            try check("Curse", types: 1, width: 69, size)
            try check("Stronghold", types: 4, width: 148.5, size)  // four types; the last one was left out
            try check("Necropolis", types: 2, width: 79, size)     // Unterschlupf: above the cost, not tiny beside it
            try check("Courser", types: 2, width: 100, size)       // Belohnung
        }
    }

    /// A name of two parts breaks between them only, so "Wohlhabendes" shrinks instead of breaking inside.
    func testTwoPartNamesBreakBetweenTheParts() {
        XCTAssertEqual("Wohlhabendes Dorf".twoLines, "Wohlhabendes\nDorf")
        XCTAssertEqual("Encampment / Plunder".twoLines, "Encampment /\nPlunder")
        XCTAssertNil("Dorf".twoLines)
        XCTAssertNil("Rat der Weisen".twoLines)
    }

    /// A name whose parts fit their line stays as it was: a little smaller on one line, not on two.
    func testFittingNameKeepsOneLine() throws {
        XCTAssertEqual(try nameLines("Royal Blacksmith", width: 99, .large), 1)      // the card picker of an iPhone SE
        XCTAssertEqual(try nameLines("Junk Dealer", width: 148.5, .accessibility5), 1)   // its table
        XCTAssertEqual(try nameLines("Royal Blacksmith", width: 99, .xxxLarge), 2)
    }

    private func nameLines(_ card: String, width: CGFloat, _ size: DynamicTypeSize) throws -> Int {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let model = AppModel(directory: folder)
        Lang.chosen = "en"
        let (grey, width, height) = try pixels(PileCard(pile: Pile(card: card, count: 1), width: width) {}
            .rotationEffect(.degrees(-tilt(card)))
            .environment(model).environment(Assets(directory: folder)).dynamicTypeSize(size), scale: 2)   // as on an iPhone SE
        let columns = width / 5..<width * 4 / 5
        var lines = 0, inText = false
        for y in 6..<height {   // down from the card's edge to the line under the name
            if columns.allSatisfy({ grey[y * width + $0] < 200 }) { break }
            let text = columns.contains { grey[y * width + $0] < 110 }
            if text, !inText { lines += 1 }
            inText = text
        }
        return lines
    }

    private func check(_ card: String, types: Int, width: CGFloat, _ size: DynamicTypeSize) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let model = AppModel(directory: folder)
        Lang.chosen = "de"
        XCTAssertEqual(model.data.cards[card]?.t.count, types)
        let lines = try typeLines(PileCard(pile: Pile(card: card, count: 1), width: width) {}
            .rotationEffect(.degrees(-tilt(card)))   // straight, so a line of text is a row of pixels
            .environment(model).environment(Assets(directory: folder)).dynamicTypeSize(size))
        XCTAssertEqual(lines.count, types, "\(card) at \(size): a type is broken or left out")
        // each of these types ends in a letter, higher than the dots of "…"
        XCTAssertFalse(lines.contains { $0.end < 0.4 }, "\(card) at \(size): a type is cut")
        XCTAssertFalse(lines.contains { $0.points < 5.5 }, "\(card) at \(size): a type is too small to read")
    }

    private func pixels(_ view: some View, scale: CGFloat = 8) throws -> (grey: [UInt8], width: Int, height: Int) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        let image = try XCTUnwrap(renderer.cgImage)
        let width = image.width, height = image.height
        // the context owns its pixels: an array handed in with & is only valid during the call
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return try withExtendedLifetime(context) {
            let pixels = try XCTUnwrap(context.data).bindMemory(to: UInt8.self, capacity: width * height)
            return (Array(UnsafeBufferPointer(start: pixels, count: width * height)), width, height)
        }
    }

    /// The lines of text at the card's bottom, right of the coin: for each, how high its last letter is, as a share of the line,
    /// and how high the line is.
    private func typeLines(_ view: some View) throws -> [(end: Double, points: Double)] {
        let (grey, width, height) = try pixels(view)
        let columns = width * 36 / 100..<width * 95 / 100
        let ink = { (x: Int, y: Int) in grey[y * width + x] < 110 }
        var lines: [Range<Int>] = [], end: Int?
        for y in (0..<height - 24).reversed() {   // up from the card's edge to the line under the art
            if columns.allSatisfy({ grey[y * width + $0] < 200 }) { break }
            let text = columns.contains { ink($0, y) }
            if text, end == nil { end = y + 1 }
            if !text, let bottom = end { lines.append(y + 1..<bottom); end = nil }
        }
        return lines.map { line in
            let used = columns.filter { x in line.contains { ink(x, $0) } }
            let last = used.suffix(max(1, used.count / 12))
            let rows = line.filter { y in last.contains { ink($0, y) } }
            return (Double((rows.last ?? 0) - (rows.first ?? 0)) / Double(line.count), Double(line.count) / 8)
        }
    }
}

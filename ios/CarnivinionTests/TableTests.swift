import UIKit
import XCTest
@testable import Carnivinion

/// The wheel's numbers and the table's pile counts, against the web app's `wheelSegments` and `tableHTML`.
final class TableTests: XCTestCase {
    static let data = CardData.load()

    func testWheelHasAtLeastEightWholeRounds() {
        XCTAssertEqual(Wheel.segments([1, 2, 3]), [1, 2, 3, 1, 2, 3, 1, 2, 3])
        XCTAssertEqual(Wheel.segments([2]).count, 8)
        XCTAssertEqual(Wheel.segments(Array(1...10)), Array(1...10))
        XCTAssertEqual(Wheel.segments([1, 2, 3, 4]).count, 8)
        XCTAssertEqual(Wheel.segments([]), [])
    }

    func testBasicSupplyForFourPlayers() {
        let kingdom = Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: [])
        let table = TableSetup(data: Self.data, kingdom: kingdom, players: 4)
        let counts = Dictionary(uniqueKeysWithValues: table.basePiles.map { ($0.card, $0.count) })
        XCTAssertEqual(counts, ["Copper": 32, "Silver": 40, "Gold": 30, "Estate": 12, "Duchy": 12, "Province": 12, "Curse": 30])
        XCTAssertEqual(table.startDeck, [Pile(card: "Copper", count: 7), Pile(card: "Estate", count: 3)])
    }

    func testTwoPlayersColonyAndShelters() {
        var kingdom = Kingdom(boxes: ["prosperity"], supply: ["Gardens"], landscapes: [])
        kingdom.colony = true
        kingdom.shelters = true
        let table = TableSetup(data: Self.data, kingdom: kingdom, players: 2)
        let counts = Dictionary(uniqueKeysWithValues: table.basePiles.map { ($0.card, $0.count) })
        XCTAssertEqual(counts["Province"], 8)
        XCTAssertEqual(counts["Colony"], 8)
        XCTAssertEqual(counts["Platinum"], 12)
        XCTAssertEqual(table.size(of: "Gardens"), 8)
        XCTAssertEqual(table.startDeck.map(\.card), ["Copper", "Necropolis", "Hovel", "Overgrown Estate"])
        XCTAssertTrue(table.aside.contains(Pile(card: "Hovel", count: 2)))
    }

    func testHeirloomReplacesACopper() {
        let kingdom = Kingdom(boxes: ["nocturne"], supply: ["Pooka"], landscapes: [])
        let table = TableSetup(data: Self.data, kingdom: kingdom, players: 3)
        XCTAssertEqual(table.startDeck.prefix(2), [Pile(card: "Copper", count: 6), Pile(card: "Cursed Gold")])
        XCTAssertEqual(table.basePiles.first, Pile(card: "Copper", count: 60 - 6 * 3))
        XCTAssertFalse(table.aside.contains { $0.card == "Cursed Gold" })
    }

    func testEveryBoxHasAnEmblem() {
        for box in Self.data.boxes {
            XCTAssertNotNil(UIImage(named: "emblem-\(box.id)"), box.id)
        }
    }
}

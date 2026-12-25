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

    func testSetupNeedsLikeTheWeb() {
        let kingdom = Kingdom(boxes: ["darkAges"], supply: ["Marauder", "Duplicate", "Black Market", "Bridge Troll", "Monument"],
                              landscapes: [])
        let table = TableSetup(data: Self.data, kingdom: kingdom, players: 4)
        XCTAssertEqual(table.setupFlags, ["ruins", "spoils", "vp", "tavern", "advminuscoin", "blackmarket"])
        XCTAssertTrue(table.aside.contains(Pile(card: "Ruins", count: 30)))
        XCTAssertTrue(table.aside.contains(Pile(card: "Spoils", count: 15)))
        XCTAssertEqual(table.matPiles.map(\.card), ["@mat:vp", "@mat:tavern", "@mat:advminuscoin", "@mat:blackmarket"])
        XCTAssertEqual(table.matPiles[1].count, 4)
        XCTAssertEqual(table.notes.first?.key, "supplyLine")
        XCTAssertTrue(table.notes.contains { $0.key == "note.tavern" })
    }

    /// Cards that gain a Cart (Arcana) put its pile beside the supply, a Project alone too.
    func testCartPileLiesBesideTheSupply() {
        for (supply, landscapes) in [(["Bourg"], []), (["Carriage House"], []), (["Trinkets"], []), (["Village"], ["Transportation"])] {
            let kingdom = Kingdom(boxes: ["arcana"], supply: supply, landscapes: landscapes)
            let table = TableSetup(data: Self.data, kingdom: kingdom, players: 3)
            XCTAssertEqual(table.aside, [Pile(card: "Cart", count: 40)], "\(supply) \(landscapes)")
            XCTAssertTrue(table.notes.contains { $0.key == "note.cart" })
        }
        // Gambler brings its Study too
        let gambler = TableSetup(data: Self.data, kingdom: Kingdom(boxes: ["arcana"], supply: ["Gambler"], landscapes: []), players: 3)
        XCTAssertEqual(gambler.aside, [Pile(card: "Mathematics"), Pile(card: "Cart", count: 40)])
        XCTAssertFalse(t("note.cart").hasPrefix("note."))
    }

    func testPlainKingdomNeedsNothingExtra() {
        let table = TableSetup(data: Self.data, kingdom: Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: []), players: 3)
        XCTAssertEqual(table.setupFlags, [])
        XCTAssertEqual(table.notes.map(\.key), ["supplyLine"])
        XCTAssertFalse(t("note.tavern").hasPrefix("note."))
        XCTAssertFalse(t("mat.tavern").hasPrefix("mat."))
    }

    /// The launch screen, splash, header and tour all name the logo by a plain string (#81).
    func testTheLogoIsThere() throws {
        XCTAssertNotNil(UIImage(named: "Logo"))
        let launch = try XCTUnwrap(Bundle.main.infoDictionary?["UILaunchScreen"] as? [String: Any])
        XCTAssertEqual(launch["UIImageName"] as? String, "LaunchLogo")   // the splash's picture, or the crown jumps
        XCTAssertNotNil(UIImage(named: "LaunchLogo"))
    }

    func testEveryBoxHasAnEmblem() {
        for box in Self.data.boxes {
            XCTAssertNotNil(UIImage(named: "emblem-\(box.id)"), box.id)
        }
    }
}

/// The type line of a pile leaves room for the whole cost badge, not only the coin (G7: Scrying Pool's potion hid "Attack").
final class CostBadgeTests: XCTestCase {
    func testTheBadgeIsAsWideAsItsParts() throws {
        let cards = TableTests.data.cards
        XCTAssertEqual(CostCoin.width(of: try XCTUnwrap(cards["Village"]), size: 30), 30)
        XCTAssertEqual(CostCoin.width(of: try XCTUnwrap(cards["Scrying Pool"]), size: 30), 30 + 1 + 19.8, accuracy: 0.001)
        XCTAssertEqual(CostCoin.width(of: try XCTUnwrap(cards["Engineer"]), size: 30), 30)   // debt alone, no 0 coin
        XCTAssertEqual(CostCoin.width(of: try XCTUnwrap(cards["Wedding"]), size: 30), 61)    // coins and debt
    }
}

import XCTest
@testable import Carnivinion

/// Repeatable random numbers, so a failing draw can be reproduced.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

final class RandomizerTests: XCTestCase {
    let data = CardData.load()
    var randomizer: Randomizer { Randomizer(data: data) }
    var allBoxes: Set<String> { Set(data.boxes.map(\.id)) }

    func testCardDataLoads() {
        XCTAssertGreaterThan(data.cards.count, 800)
        XCTAssertEqual(data.boxes.count, 18)
        XCTAssertFalse(data.official.isEmpty)
    }

    func testEveryBoxCardExists() {
        for box in data.boxes {
            for key in data.cardKeys(inBox: box.id) {
                XCTAssertNotNil(data.cards[key], "\(box.id): \(key)")
            }
        }
    }

    func testStringsAreLocalized() {
        XCTAssertNotEqual(t("kingdomT"), "kingdomT")
        XCTAssertNotEqual(t("newKingdom"), "newKingdom")
        XCTAssertEqual(t("drawN", ["n": "3"]).contains("3"), true)
    }

    func testNoOwnedBoxesDrawsNothing() {
        var rng = SeededGenerator(state: 1)
        XCTAssertNil(randomizer.draw(settings: Settings(), using: &rng))
    }

    func testBoxCountRangeIsClamped() {
        XCTAssertEqual(randomizer.boxCountRange(ownedCount: 2, min: 1, max: 3), 1...2)
        XCTAssertEqual(randomizer.boxCountRange(ownedCount: 10, min: 4, max: 3), 3...3)
        XCTAssertEqual(randomizer.boxCountRange(ownedCount: 0, min: 1, max: 3), 1...1)
    }

    func testDrawGivesTenDifferentKingdomCardsFromEveryDrawnBox() {
        var settings = Settings()
        settings.owned = allBoxes
        for seed in UInt64(1)...200 {
            var rng = SeededGenerator(state: seed)
            guard let kingdom = randomizer.draw(settings: settings, using: &rng) else { return XCTFail("no kingdom") }
            XCTAssertEqual(kingdom.supply.count, 10)
            XCTAssertEqual(Set(kingdom.supply).count, 10)
            XCTAssertTrue((1...3).contains(kingdom.boxes.count))
            XCTAssertLessThanOrEqual(kingdom.landscapes.count, 2)
            for key in kingdom.supply { XCTAssertEqual(data.cards[key]?.k, "K") }
            for box in kingdom.boxes {
                XCTAssertFalse(data.cardKeys(inBox: box).isDisjoint(with: kingdom.supply), "seed \(seed): nothing from \(box)")
            }
        }
    }

    func testSmallBoxIsFilledUpFromOtherOwnedBoxes() {
        // Alchemy alone has fewer than 10 kingdom cards.
        var rng = SeededGenerator(state: 7)
        let kingdom = randomizer.deal(boxes: ["alchemy"], owned: ["alchemy", "dominion"], maxLandscapes: 2, using: &rng)
        XCTAssertEqual(Set(kingdom.supply).count, 10)
        XCTAssertTrue(kingdom.landscapes.isEmpty)
    }

    func testSettingsAndHistorySurviveARestart() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let first = AppModel(data: data, directory: dir)
        first.settings.owned = ["dominion"]
        first.drawKingdom()
        first.save()
        let second = AppModel(data: data, directory: dir)
        XCTAssertEqual(second.settings.owned, ["dominion"])
        XCTAssertEqual(second.history, first.history)
        XCTAssertEqual(second.currentGameID, first.history.first?.id)
        try? FileManager.default.removeItem(at: dir)
    }
}

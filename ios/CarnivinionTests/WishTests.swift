import XCTest
@testable import Carnivinion

/// "Describe a game" (#152): reading a wish and finding ten cards for it.
final class WishTests: XCTestCase {
    private let owner = "I would like a fun game with a lot of interaction with other player (such as mascarade) and attacks but nice reactions"

    private func engine(owned: Set<String>? = nil, seed: UInt64 = 1, _ change: (inout Settings) -> Void = { _ in }) -> Randomizer<SeededGenerator> {
        var settings = Settings()
        settings.owned = owned ?? Set(RandomizerTests.data.boxes.map(\.id))
        change(&settings)
        return Randomizer(data: RandomizerTests.data, settings: settings, rng: SeededGenerator(state: seed))
    }

    func testReadsTheOwnersSentence() {
        let wish = engine().readWish(owner)
        XCTAssertEqual(wish.want, ["social": .many, "attack": .some, "react": .some])
        XCTAssertEqual(wish.cards, ["Masquerade"])   // though written "mascarade"
    }

    func testFindsTheOwnersKingdom() throws {
        for seed in 1...5 as ClosedRange<UInt64> {
            var engine = engine(seed: seed)
            let found = try XCTUnwrap(engine.find(engine.readWish(owner), count: 3, prefer: ["seaside"]))
            XCTAssertEqual(Set(found.cards).count, 10)
            XCTAssertEqual(found.boxes.count, 3)
            XCTAssertTrue(found.boxes.contains("seaside") && found.boxes.contains("intrigue"))
            XCTAssertTrue(found.cards.contains("Masquerade"))
            let count = { (label: String) in found.cards.filter { found.labels[$0]?.contains(label) == true }.count }
            XCTAssertGreaterThanOrEqual(count("attack"), 2)
            XCTAssertGreaterThanOrEqual(count("react"), 2)
            XCTAssertGreaterThanOrEqual(count("social"), 3)
            XCTAssertFalse(engine.wishPairs(found).isEmpty)
        }
    }

    func testReadsGermanAndNegation() {
        let read = { self.engine().readWish($0) }
        XCTAssertEqual(read("viel Interaktion, Angriffe, aber schöne Reaktionen").want, ["social": .many, "attack": .some, "react": .some])
        XCTAssertEqual(read("Angriffe mag ich nicht, dafür viele Kombos").want, ["attack": .none, "combo": .many])
        XCTAssertEqual(read("nicht zu viele Angriffe").want, ["attack": .few])
        XCTAssertEqual(read("no attacks, village, draw").want, ["attack": .none, "village": .some, "draw": .some])
        XCTAssertEqual(read("a peaceful game").want, ["attack": .none])
        let boxes = read("zwei Boxen, gern Blütezeit, ohne Seehexe")
        XCTAssertEqual(boxes.count, 2)
        XCTAssertEqual(boxes.boxes, ["prosperity"])
        XCTAssertEqual(boxes.not, ["Sea Hag"])
        XCTAssertTrue(read("ein lustiger Abend mit Freunden").isEmpty)
    }

    func testNoAttacksMeansNone() throws {
        var engine = engine()
        let found = try XCTUnwrap(engine.find(engine.readWish("ohne Angriffe"), count: nil, prefer: []))
        XCTAssertFalse(found.cards.contains { engine.has($0, "Attack") || ["Barbarian", "Knights", "Augurs"].contains($0) })
    }

    func testACardNotOwnedStandsForWhatItDoes() {
        let wish = engine(owned: ["dominion"]).readWish("wie Maskerade")
        XCTAssertEqual(wish.missing, ["Masquerade"])
        XCTAssertTrue(wish.cards.isEmpty)
        XCTAssertEqual(wish.want["social"], .some)
    }

    func testTooFewCardsFindsNothing() {
        var engine = engine(owned: ["dominion"]) { $0.blocked = Array(RandomizerTests.data.cardKeys(inBox: "dominion").sorted().dropLast(9)) }
        XCTAssertNil(engine.find(Wish(), count: nil, prefer: []))
    }

    /// Every name in the lists is a kingdom card, and every label and pair has its text.
    func testTheListsNameRealCards() {
        let wish = RandomizerTests.data.wish
        for (label, cards) in wish.cards {
            for card in cards { XCTAssertEqual(RandomizerTests.data.cards[card]?.k, "K", "\(label): \(card)") }
        }
        for key in Set(wish.words.keys).union(wish.cards.keys).subtracting(["peace"]).map({ "wl_" + $0 }) + wish.pairs.map({ "wp_\($0[0])_\($0[1])" }) {
            XCTAssertNotEqual(t(key), key)
        }
    }

    /// Played whatever the game mode is: the wish says which cards.
    @MainActor
    func testTheFoundCardsAreDealt() throws {
        let model = AppModel(data: RandomizerTests.data, directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        model.settings.owned = Set(RandomizerTests.data.boxes.map(\.id))
        model.settings.mode = "peace"
        var engine = model.engine()
        let found = try XCTUnwrap(engine.find(engine.readWish("many attacks"), count: 2, prefer: []))
        XCTAssertTrue(model.deal(boxes: found.boxes, picked: (found.cards, []), wish: true))
        XCTAssertEqual(model.currentGame?.kingdom.supply, found.cards)
        XCTAssertNil(model.currentGame?.kingdom.mode)
    }

    /// Fool's Gold and Market Square only name trashing, Old Witch lets the others trash.
    func testTrashingFromTheHand() {
        let engine = engine()
        for card in ["Fool's Gold", "Market Square", "Old Witch"] { XCTAssertFalse(engine.meets("trash", card), card) }
        for card in ["Chapel", "Raze", "Masquerade", "Steward"] { XCTAssertTrue(engine.meets("trash", card), card) }
    }
}

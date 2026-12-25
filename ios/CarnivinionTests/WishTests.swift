import XCTest
@testable import Carnivinion

/// "Describe a game" (#152): reading a wish and finding ten cards for it.
final class WishTests: XCTestCase {
    private let owner = "I would like a fun game with a lot of interaction with other player (such as mascarade) "
        + "and attacks but nice reactions"

    private func engine(owned: Set<String>? = nil, seed: UInt64 = 1,
                        _ change: (inout Settings) -> Void = { _ in }) -> Randomizer<SeededGenerator> {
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
        XCTAssertEqual(read("viel Interaktion, Angriffe, aber schöne Reaktionen").want,
                       ["social": .many, "attack": .some, "react": .some])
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

    /// Sentences a review found read as their opposite.
    func testANotStaysANot() {
        let cases: [(String, [String: Wish.Much])] = [
            ("I don't like attacks", ["attack": .none]), ("no more attacks", ["attack": .none]), ("angriffsfrei", ["attack": .none]),
            ("Wir hassen Angriffe", ["attack": .none]), ("bitte nicht mit Angriffen", ["attack": .none]),
            ("nicht viele Angriffe", ["attack": .few]), ("not much luck", ["luck": .few]),
            ("viele Angriffe mag ich nicht", ["attack": .few]),
            ("no problem with attacks", ["attack": .some]), ("viel Interaktion ohne lange Wartezeiten", ["social": .many]),
            ("a game with many attacks that never gets boring", ["attack": .many]),
            ("without downtime and many attacks", ["attack": .many]), ("I mean lots of money", ["money": .many]),
            ("within 30 minutes", [:]), ("a tactical game for Familien", [:])
        ]
        for (text, want) in cases {
            let wish = engine().readWish(text)
            XCTAssertEqual(wish.want, want, text)
            XCTAssertTrue(wish.cards.isEmpty, text)
        }
        let boxes = engine().readWish("viel Geld ohne Blütezeit")
        XCTAssertEqual(boxes.want, ["money": .many])
        XCTAssertEqual(boxes.out, ["prosperity"])
        XCTAssertTrue(boxes.boxes.isEmpty)
        XCTAssertEqual(engine().readWish("King’s Court please").cards, ["King's Court"])
    }

    func testABlockedOrRejectedCardStaysOut() throws {
        var engine = engine { $0.blocked = ["Masquerade"] }
        XCTAssertEqual(engine.readWish("like Masquerade").missing, ["Masquerade"])
        let found = try XCTUnwrap(engine.find(engine.readWish("Militia and no Militia, ohne Seaside"), count: 6, prefer: []))
        XCTAssertFalse(found.cards.contains("Militia") || found.boxes.contains("seaside"))
        XCTAssertTrue(found.avoid.contains("Militia"))
    }

    func testAReactionComesWithTheAttacks() throws {
        for seed in 1...5 as ClosedRange<UInt64> {
            var engine = engine(seed: seed) { $0.reactionWithAttack = true }
            let found = try XCTUnwrap(engine.find(engine.readWish("many attacks"), count: 3, prefer: []))
            XCTAssertTrue(found.cards.contains { engine.has($0, "Reaction") })
        }
    }

    /// Riverboat's set-aside pile comes from the whole collection: no Attack there either.
    @MainActor
    func testTheExtraPilesKeepToTheWish() throws {
        let model = model()
        var engine = model.engine()
        let found = try XCTUnwrap(engine.find(engine.readWish("ohne Angriffe, mit Riverboat und Ferryman"), count: 3, prefer: []))
        for _ in 0..<40 {
            XCTAssertTrue(model.deal(boxes: found.boxes, picked: (found.cards, []), avoid: found.avoid))
            let kingdom = try XCTUnwrap(model.currentGame?.kingdom)
            XCTAssertNotNil(kingdom.river)
            XCTAssertFalse(kingdom.inGame.contains { engine.has($0, "Attack") })
        }
        XCTAssertTrue(model.settings.blocked.isEmpty)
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
        let cards = RandomizerTests.data.cardKeys(inBox: "dominion").filter { RandomizerTests.data.cards[$0]?.k == "K" }.sorted()
        var engine = engine(owned: ["dominion"]) { $0.blocked = Array(cards.dropLast(9)) }
        XCTAssertNil(engine.find(Wish(), count: nil, prefer: []))
    }

    /// Every name in the lists is a kingdom card, and every label and pair has its text.
    func testTheListsNameRealCards() {
        let wish = RandomizerTests.data.wish
        for (label, cards) in wish.cards {
            for card in cards { XCTAssertEqual(RandomizerTests.data.cards[card]?.k, "K", "\(label): \(card)") }
        }
        let labels = Set(wish.words.keys).union(wish.cards.keys).subtracting(["peace"]).map { "wl_" + $0 }
        for key in labels + wish.pairs.map({ "wp_\($0[0])_\($0[1])" }) { XCTAssertNotEqual(t(key), key) }
    }

    /// Played whatever the game mode is: the wish says which cards.
    @MainActor
    func testTheFoundCardsAreDealt() throws {
        let model = model()
        model.settings.mode = "peace"
        var engine = model.engine()
        let found = try XCTUnwrap(engine.find(engine.readWish("many attacks"), count: 2, prefer: []))
        XCTAssertTrue(model.deal(boxes: found.boxes, picked: (found.cards, []), avoid: found.avoid))
        XCTAssertEqual(model.currentGame?.kingdom.supply, found.cards)
        XCTAssertNil(model.currentGame?.kingdom.mode)
    }

    /// Fool's Gold and Market Square only name trashing, Old Witch lets the others trash.
    func testTrashingFromTheHand() {
        let engine = engine()
        for card in ["Fool's Gold", "Market Square", "Old Witch"] { XCTAssertFalse(engine.meets("trash", card), card) }
        for card in ["Chapel", "Raze", "Masquerade", "Steward"] { XCTAssertTrue(engine.meets("trash", card), card) }
    }

    /// A fresh app that owns every box.
    @MainActor
    private func model() -> AppModel {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let model = AppModel(data: RandomizerTests.data, directory: directory)
        model.settings.owned = Set(RandomizerTests.data.boxes.map(\.id))
        return model
    }
}

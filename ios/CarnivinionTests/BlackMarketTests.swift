import XCTest
@testable import Carnivinion

/// The Black Market deck: unused kingdom cards from the owned boxes, without blocked ones.
final class BlackMarketTests: XCTestCase {
    static let data = CardData.load()

    func testDeckHasFifteenUnusedOwnedCards() throws {
        var settings = Settings()
        settings.owned = ["dominion", "intrigue", "seaside", "prosperity"]
        settings.blocked = ["Moat", "Courtyard"]
        var engine = Randomizer(data: Self.data, settings: settings, rng: SeededGenerator(state: 7))
        let (kingdom, _) = try engine.deal(boxes: ["dominion", "intrigue"])
        let owned = Set(settings.owned.flatMap(engine.boxCards))
        for seed in 1...20 {
            engine.rng = SeededGenerator(state: UInt64(seed))
            let deck = engine.blackMarketDeck(count: 15, for: kingdom)
            XCTAssertEqual(deck.count, 15)
            XCTAssertEqual(Set(deck).count, 15)
            for card in deck {
                XCTAssertFalse(kingdom.inGame.contains(card), card)
                XCTAssertFalse(settings.blocked.contains(card), card)
                XCTAssertTrue(owned.contains(card), card)
                XCTAssertTrue(engine.isKingdom(card), card)
            }
        }
    }

    func testSmallCollectionGivesWhatIsLeft() {
        var settings = Settings()
        settings.owned = ["dominion"]
        var engine = Randomizer(data: Self.data, settings: settings, rng: SeededGenerator(state: 1))
        let all = engine.ownedPool().kingdom
        let kingdom = Kingdom(boxes: ["dominion"], supply: Array(all.prefix(10)), landscapes: [])
        XCTAssertEqual(Set(engine.blackMarketDeck(count: 100, for: kingdom)), Set(all.dropFirst(10)))
    }
}

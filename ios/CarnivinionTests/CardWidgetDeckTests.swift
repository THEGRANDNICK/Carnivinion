import Foundation
import Testing
@testable import Carnivinion

/// The "Card" widget (#29): its search in both languages and its random card.
struct CardWidgetDeckTests {
    private func card(_ key: String, _ en: String, _ de: String) -> CardWidgetDeck.Card {
        .init(key: key, name: de, names: [en, de], cost: "3", potion: 0, debt: 0, types: "Aktion", box: "dominion", text: "")
    }

    private var deck: CardWidgetDeck {
        CardWidgetDeck(cards: [card("Village", "Village", "Dorf"), card("Smithy", "Smithy", "Schmiede"),
                               card("Market", "Market", "Markt"), card("Cellar", "Cellar", "Keller")])
    }

    @Test func findsACardByItsGermanAndItsEnglishName() {
        #expect(deck.search("dorf").map(\.key) == ["Village"])
        #expect(deck.search("Village").map(\.key) == ["Village"])
        #expect(deck.search("").count == 4)
    }

    @Test func theAppWritesTheOwnedKingdomCards() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: RandomizerTests.data, directory: dir)
        model.settings.owned = ["dominion"]
        let deck = model.widgetDeck
        #expect(deck.card("Village") != nil && deck.search("Dorf").contains { $0.key == "Village" })
        #expect(deck.cards.allSatisfy { model.data.cardKeys(inBox: "dominion").contains($0.key) })
    }

    @Test func theRandomCardStaysWithinAStepAndChangesAtTheNext() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let step = CardWidgetDeck.step(at: date, pace: .hourly)
        let next = CardWidgetDeck.nextChange(after: date, pace: .hourly)
        #expect(next > date && next.timeIntervalSince(date) <= 3600)
        #expect(CardWidgetDeck.step(at: next.addingTimeInterval(-1), pace: .hourly) == step)
        #expect(CardWidgetDeck.step(at: next, pace: .hourly) == step + 1)
        #expect(deck.random(step: step) == deck.random(step: step))
        #expect(deck.random(step: 4) != deck.random(step: 5))   // within one round through the deck
    }

    @Test func noCardComesBackBeforeAllWereShown() {
        for round in 0..<5 {
            let shown = (round * 4..<round * 4 + 4).compactMap { deck.random(step: $0)?.key }
            #expect(Set(shown).count == 4)
        }
    }
}

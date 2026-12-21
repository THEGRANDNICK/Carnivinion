import Foundation
import UIKit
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

    /// The phone's keyboard types a curly apostrophe: "Witch’s" still finds Witch's Apprentice.
    @Test func aCurlyApostropheFindsTheCard() {
        let deck = CardWidgetDeck(cards: [card("Witch's Apprentice", "Witch's Apprentice", "Hexenlehrling")])
        #expect(deck.search("Witch\u{2019}s").map(\.key) == ["Witch's Apprentice"])
    }

    /// Every expansion's cards, owned or not, so the widget can show Arcana without owning it.
    @Test func theAppWritesTheKingdomCardsOfEveryExpansion() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: RandomizerTests.data, directory: dir)
        model.settings.owned = ["dominion"]
        let deck = model.widgetDeck
        #expect(deck.card("Village") != nil && deck.search("Dorf").contains { $0.key == "Village" })
        let arcana = model.data.cardKeys(inBox: "arcana").filter { model.data.cards[$0]?.k == "K" }
        #expect(!arcana.isEmpty && arcana.allSatisfy { deck.card($0) != nil })
        #expect(deck.boxes?.contains { $0.id == "arcana" } == true && deck.boxes?.contains { $0.id == "dominion" } == true)
        #expect(deck.only(boxes: ["arcana"]).cards.allSatisfy { $0.box == "arcana" })
    }

    @Test func chosenExpansionsLimitTheRandomCard() {
        var deck = self.deck
        deck.cards[0].box = "arcana"
        deck.boxes = [.init(id: "dominion", name: "Dominion"), .init(id: "arcana", name: "Arcana")]
        let arcana = deck.only(boxes: ["arcana"])
        #expect(arcana.cards.map(\.key) == ["Village"] && arcana.boxes?.map(\.id) == ["arcana"])
        #expect((0..<8).allSatisfy { arcana.random(step: $0)?.key == "Village" })
        #expect(deck.only(boxes: []).cards.count == 4)            // none chosen: every card
        #expect(deck.only(boxes: ["seaside"]).cards.count == 4)   // no cards there: every card
    }

    /// A deck file from the app before this change has no expansions and still opens.
    @Test func anOlderDeckFileStillReads() throws {
        let old = #"{"cards":[{"key":"Village","name":"Dorf","names":["Village","Dorf"],"cost":"3","potion":0,"debt":0,"types":"Aktion","box":"dominion","text":""}]}"#
        let deck = try JSONDecoder().decode(CardWidgetDeck.self, from: Data(old.utf8))
        #expect(deck.cards.count == 1 && deck.boxes == nil)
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

/// The players' own card pictures go small into the widget's folder, and leave it when removed (#36).
@MainActor struct WidgetPictureTests {
    @Test func cardPicturesAreSharedAndRemoved() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let assets = Assets(directory: root.appendingPathComponent("Assets"))
        let jpeg = try #require(UIGraphicsImageRenderer(size: CGSize(width: 800, height: 1200)).image { context in
            UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 800, height: 1200))
        }.jpegData(compressionQuality: 0.8))
        #expect(await assets.putPicture(jpeg, for: "Village"))
        #expect(await assets.putPicture(jpeg, for: "box:dominion"))
        let folder = root.appendingPathComponent("widget")
        await assets.shareWithWidget(folder, emblems: [:])
        let file = CardWidgetDeck.pictureFile("Village", in: folder)
        let shared = try #require(UIImage(contentsOfFile: file.path))
        #expect(max(shared.size.width, shared.size.height) == 720)   // sharp on a medium widget, not the old 300
        #expect(Set(try FileManager.default.contentsOfDirectory(atPath: folder.path)) == [file.lastPathComponent, "side-720"])
        assets.remove("Village")
        await assets.shareWithWidget(folder, emblems: [:])
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    /// A box's emblem made from the player's pictures reaches the widget, so it shows the same emblem as the table.
    @Test func boxEmblemsFromOwnPicturesAreShared() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let assets = Assets(directory: root.appendingPathComponent("Assets"))
        let jpeg = try #require(UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200)).image { context in
            UIColor.blue.setFill(); context.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
        }.jpegData(compressionQuality: 0.8))
        #expect(await assets.putPicture(jpeg, for: "box:dominion"))
        #expect(await assets.putPicture(jpeg, for: "icon:menagerie:2"))
        #expect(await assets.putPicture(jpeg, for: "icon:menagerie:c1"))
        #expect(await assets.putPicture(jpeg, for: "icon:nobox:9"))      // an edition the emblem never reads
        #expect(await assets.putPicture(jpeg, for: "Village"))
        let emblems = Emblem.forWidget(assets)
        #expect(Set(emblems.keys) == ["dominion", "menagerie"])
        let folder = root.appendingPathComponent("widget")
        await assets.shareWithWidget(folder, emblems: emblems)
        let file = CardWidgetDeck.emblemFile("dominion", in: folder)
        #expect(Set(try FileManager.default.contentsOfDirectory(atPath: folder.path)) == Set([
            file.lastPathComponent, CardWidgetDeck.emblemFile("menagerie", in: folder).lastPathComponent,
            CardWidgetDeck.pictureFile("Village", in: folder).lastPathComponent, "side-720"]))
        let shared = try #require(UIImage(contentsOfFile: file.path)?.cgImage)
        #expect(shared.width == 168)   // drawn at the widget's 56 points, 3×
        let revision = assets.revision
        #expect(!assets.emblemsStale)
        #expect(await assets.putPicture(jpeg, for: "box:dominion"))   // replaced under the same key
        #expect(assets.revision > revision && assets.emblemsStale)
        #expect(await assets.putPicture(jpeg, for: "Smithy"))           // a card picture: the emblems stay
        await assets.shareWithWidget(folder, emblems: nil)
        #expect(FileManager.default.fileExists(atPath: file.path))
        assets.remove("box:dominion")
        await assets.shareWithWidget(folder, emblems: Emblem.forWidget(assets))
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }
}

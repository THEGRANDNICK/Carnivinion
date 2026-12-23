import XCTest
@testable import Carnivinion

/// The card catalog, choosing a replacement, the rulebooks' kingdoms and own cards (web `renderCards`, `pickerSheet`,
/// `officialFits`, `registerCustom`).
final class CatalogTests: XCTestCase {
    var data: CardData { RandomizerTests.data }

    /// "702 von 716 Karten haben ein Bild" with every picture loaded: the 14 split and mixed piles were counted
    /// as cards of their own, but their pictures belong to their cards (owner 2026-12-22).
    func testPictureCountCountsPilesByTheirCards() {
        let cards = data.pictureCards(inBoxes: data.boxes.map(\.id))
        for pile in ["Augurs", "Castles", "Knights", "Settlers - Bustling Village", "Sauna - Avanto"] {
            XCTAssertFalse(cards.contains(pile), pile)
            XCTAssertFalse(data.pileMembers(pile).isEmpty, pile)
            XCTAssertTrue(data.pileMembers(pile).allSatisfy(cards.contains), pile)
        }
        XCTAssertTrue(cards.contains("Village"))
        XCTAssertFalse(cards.contains("Witch's Tower"))   // comes with Witch's Apprentice, not a card of its own here
    }

    func engine(_ data: CardData? = nil, _ change: (inout Settings) -> Void = { _ in }) -> Randomizer<SeededGenerator> {
        var settings = Settings()
        change(&settings)
        return Randomizer(data: data ?? self.data, settings: settings, rng: SeededGenerator(state: 3))
    }

    // MARK: catalog

    func testCatalogSplitsSortsAndSearches() {
        let engine = self.engine { $0.owned = ["dominion", "adventures"] }
        let owned = engine.catalog("owned", query: "", name: { $0 })
        XCTAssertTrue(owned.kingdom.contains("Village"))
        XCTAssertTrue(owned.landscapes.contains { data.cards[$0]?.k == "L" })
        XCTAssertFalse(owned.all.contains("Lighthouse"))
        let costs = owned.kingdom.compactMap { data.cards[$0]?.costKey }
        XCTAssertEqual(costs, costs.sorted())
        XCTAssertEqual(Set(owned.all).count, owned.all.count)

        XCTAssertTrue(engine.catalog("all", query: "", name: { $0 }).all.contains("Lighthouse"))
        XCTAssertEqual(engine.catalog("seaside", query: "", name: { $0 }).kingdom.isEmpty, false)
        XCTAssertFalse(engine.catalog("seaside", query: "", name: { $0 }).all.contains("Village"))
        // the German name finds it too
        XCTAssertEqual(engine.catalog("owned", query: "dorf", name: { $0 }).kingdom, ["Village"])
        XCTAssertTrue(engine.catalog("owned", query: "zzzz", name: { $0 }).all.isEmpty)
    }

    // MARK: replace with a chosen card

    func testChoicesAreTheCandidatesNotOnTheTable() throws {
        var engine = self.engine { $0.owned = ["dominion"] }
        let (kingdom, _) = try engine.deal(boxes: ["dominion"])
        let old = kingdom.supply[0]
        let choices = engine.choices(replacing: old, in: kingdom, name: { $0 })
        XCTAssertFalse(choices.isEmpty)
        XCTAssertTrue(choices.allSatisfy { !kingdom.supply.contains($0) && data.cards[$0]?.k == "K" })
        XCTAssertTrue(engine.choices(replacing: "Lighthouse", in: kingdom, name: { $0 }).isEmpty)
        let chosen = try XCTUnwrap(choices.last)
        let new = try XCTUnwrap(engine.replace(old, with: chosen, in: kingdom))
        XCTAssertTrue(new.supply.contains(chosen))
        XCTAssertFalse(new.supply.contains(old))
    }

    // MARK: rulebook kingdoms

    func testRecommendedKingdomsFitTheCollection() {
        let base = engine { $0.owned = ["dominion"] }.recommendedForCollection()
        XCTAssertTrue(base.contains { $0.n == "First Game" })
        let dominion = data.cardKeys(inBox: "dominion")
        XCTAssertTrue(base.allSatisfy { $0.s.allSatisfy(dominion.contains) })
        let blocked = engine {
            $0.owned = ["dominion"]
            $0.blocked = ["Cellar"]
        }.recommendedForCollection()
        XCTAssertFalse(blocked.contains { $0.n == "First Game" })
        XCTAssertGreaterThan(engine { $0.owned = Set(data.boxes.map(\.id)) }.recommendedForCollection().count, base.count)
    }

    // MARK: own cards

    func testCustomCardsBecomeTheirOwnBox() {
        let custom = [CustomCard(id: "a", n: "Brunnen", c: "4", t: ["Action", "Attack"], d: "+2 Karten"),
                      CustomCard(id: "b", n: "Fest", c: "2", t: ["Event"], d: ""),
                      CustomCard(id: "c", n: "Leer", c: "3", t: [], d: "")]
        let mine = data.adding(custom, boxName: ["My cards", "Eigene Karten"])
        XCTAssertEqual(mine.cards["custom:a"]?.k, "K")
        XCTAssertEqual(mine.cards["custom:a"]?.coins, 4)
        XCTAssertEqual(mine.cards["custom:b"]?.k, "L")
        XCTAssertEqual(mine.cards["custom:c"]?.t, ["Action"])
        XCTAssertEqual(mine.boxes.last?.id, "custom")
        XCTAssertEqual(mine.cardKeys(inBox: "custom"), ["custom:a", "custom:b", "custom:c"])
        XCTAssertEqual(mine.boxes.count, data.boxes.count + 1)
        // added again (after a change) the box is replaced, not doubled
        XCTAssertEqual(mine.adding(custom, boxName: []).boxes.count, data.boxes.count + 1)

        let engine = self.engine(mine) { $0.owned = ["dominion", "custom"] }
        XCTAssertTrue(engine.ownedBoxes().contains("custom"))
        XCTAssertTrue(engine.ownedPool().kingdom.contains("custom:a"))
        XCTAssertTrue(engine.ownedPool().landscapes.contains("custom:b"))
        XCTAssertEqual(engine.box(of: "custom:a"), "custom")
    }

    func testOwnCardsLieInTheirBoxes() throws {
        let mine = data.adding([CustomCard(id: "a", n: "Brunnen", c: "4", t: ["Action"], d: ""),
                                CustomCard(id: "b", n: "Hof", c: "4", t: ["Action"], d: "", b: "Nick's Box/1"),
                                CustomCard(id: "c", n: "Tor", c: "4", t: ["Action"], d: "", b: "fan"),
                                CustomCard(id: "d", n: "Turm", c: "4", t: ["Action"], d: "", b: "Nick's Box/1")],
                               boxName: ["My cards", "Eigene Karten"])
        XCTAssertEqual(mine.boxes.map(\.id).suffix(3), ["fan", "custom", "own:Nick's%20Box%2F1"])   // as the website writes it
        XCTAssertEqual(mine.boxes.last?.n, ["Nick's Box/1", "Nick's Box/1"])
        XCTAssertEqual(mine.cardKeys(inBox: "own:Nick's%20Box%2F1"), ["custom:b", "custom:d"])
        XCTAssertEqual(mine.cardKeys(inBox: "fan"), ["Archivist (Fan)", "custom:c"])
        // added again without it, the fan box has only its printed card
        XCTAssertEqual(mine.adding([CustomCard(id: "a", n: "Brunnen", c: "4", t: ["Action"], d: "")], boxName: []).cardKeys(inBox: "fan"),
                       ["Archivist (Fan)"])

        // a shared code means the same to someone without these cards, the newest expansion's cards too
        let kingdom = Kingdom(boxes: ["arcana", "own:Nick's%20Box%2F1"], supply: ["Village", "Bourg", "custom:b"], landscapes: [])
        let there = try XCTUnwrap(ShareCode(data: data).decode(ShareCode(data: mine).encode(kingdom)))
        XCTAssertEqual(there.supply, ["Village", "Bourg"])
        XCTAssertEqual(there.boxes, ["arcana"])
        let other = data.adding([CustomCard(id: "z", n: "Anders", c: "4", t: ["Action"], d: "")], boxName: [])
        XCTAssertEqual(ShareCode(data: other).decode(ShareCode(data: mine).encode(kingdom))?.supply, ["Village", "Bourg"])
    }

    func testSavingIntoANamedBoxOwnsIt() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: data, directory: dir)
        model.saveCustom(CustomCard(id: "x1", n: "Brunnen", c: "4", t: ["Action"], d: "", b: model.box(named: "Spieleabend")))
        XCTAssertEqual(model.playableBoxes, ["dominion", "own:Spieleabend"])
        XCTAssertEqual(model.boxName("own:Spieleabend"), "Spieleabend")
        XCTAssertEqual(model.box(named: "spieleabend"), "Spieleabend")
        model.settings.owned.remove("own:Spieleabend")
        model.saveCustom(CustomCard(id: "x1", n: "Quelle", c: "4", t: ["Action"], d: "", b: "Spieleabend"))
        XCTAssertFalse(model.playableBoxes.contains("own:Spieleabend"))   // a corrected name does not switch the box on
        XCTAssertEqual(model.box(named: "fan-karten"), "fan")
        XCTAssertNil(model.box(named: "Eigene Karten"))
    }

    func testCustomCardsReadTheWebFile() throws {
        let web = #"[{"id":"c1","n":"Brunnen","c":5,"t":["Action"],"d":"Text"},{"id":"c2","n":"Hof","c":"3","t":["Victory"],"d":""}]"#
        let cards = try JSONDecoder().decode([CustomCard].self, from: Data(web.utf8))
        XCTAssertEqual(cards.map(\.c), ["5", "3"])
        let again = try JSONSerialization.jsonObject(with: JSONEncoder().encode(cards)) as? [[String: Any]]
        XCTAssertEqual(again?.first?.keys.sorted(), ["c", "d", "id", "n", "t"])
        XCTAssertTrue(CustomCard.newID().hasPrefix("c"))
    }

    /// A burst of changes is saved once in the background; a later save still writes the newest state (#79).
    @MainActor func testSavesInTheBackgroundKeepTheNewestState() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: data, directory: dir)
        model.settings.players = 5
        model.saveSoon()
        model.saveSoon()
        try await Task.sleep(for: .milliseconds(100))
        model.settings.players = 2
        model.settings.catalogPictures = true
        model.save()
        XCTAssertEqual(AppModel(data: data, directory: dir).settings.players, 2)
        XCTAssertTrue(AppModel(data: data, directory: dir).settings.catalogPictures)
    }

    /// The playable boxes are worked out once, and again after each change of the collection (#79).
    func testPlayableBoxesFollowTheCollection() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: data, directory: dir)
        model.settings.owned = ["dominion"]
        XCTAssertEqual(model.playableBoxes, ["dominion"])
        model.settings.owned.insert("intrigue")
        XCTAssertEqual(Set(model.playableBoxes), ["dominion", "intrigue"])
        model.saveCustom(CustomCard(id: "x2", n: "Brunnen", c: "4", t: ["Action"], d: ""))
        XCTAssertTrue(model.playableBoxes.contains("custom"))
    }

    func testSavingAnOwnCardDealsIt() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: data, directory: dir)
        model.saveCustom(CustomCard(id: "x1", n: "Brunnen", c: "4", t: ["Action"], d: ""))
        XCTAssertNotNil(model.data.cards["custom:x1"])
        XCTAssertTrue(model.settings.owned.contains("custom"))
        XCTAssertTrue(model.engine().ownedPool().kingdom.contains("custom:x1"))
        model.save()
        let again = AppModel(data: data, directory: dir)
        XCTAssertEqual(again.cardName("custom:x1"), "Brunnen")
        again.deleteCustom("x1")
        XCTAssertNil(again.data.cards["custom:x1"])
    }

    func testPlayingARecommendedKingdomPutsItOnTheTable() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: data, directory: dir)
        let first = try XCTUnwrap(data.official.first { $0.n == "First Game" })
        model.playRecommended(first)
        XCTAssertEqual(model.currentGame?.kingdom.recommended, "First Game")
        XCTAssertEqual(Set(model.currentGame?.kingdom.supply ?? []), Set(first.s))
        XCTAssertEqual(model.tab, .kingdom)
        XCTAssertNotNil(model.seen.lastGame["Cellar"])
        XCTAssertFalse(model.currentGame?.kingdom.shared ?? true, "a rulebook kingdom did not come from a link")
    }

    // MARK: pictures of a pile

    func testPileMembersAreItsCardsCheapestFirst() {
        XCTAssertEqual(data.pileMembers("Augurs"), ["Herb Gatherer", "Acolyte", "Sorceress", "Sibyl"])
        XCTAssertEqual(data.pileMembers("Catapult - Rocks"), ["Catapult", "Rocks"])
        XCTAssertEqual(data.pileMembers("Knights").first, "Knights#Dame Anna")
        XCTAssertEqual(data.pileMembers("Castles").count, 8)
        XCTAssertEqual(data.pileMembers("Village"), [])
        XCTAssertEqual(data.pileMembers("Hermit"), [], "a group member is no pile of its own")
        XCTAssertEqual(data.pileMembers("Loot").count, 15, "Loot's cards come from its own text")
        XCTAssertEqual(data.pileMembers("Ruins").first, "Ruins#Abandoned Mine")
        XCTAssertEqual(data.pileMembers("Envious / Deluded"), ["Envious / Deluded#Envious", "Envious / Deluded#Deluded"])
        XCTAssertEqual(data.subCard("Ruins#Abandoned Mine", language: 1)?.name, "Verlassene Mine")
        XCTAssertEqual(data.subCard("Ruins#Abandoned Mine", language: 0)?.text, "+1 Coin")
        XCTAssertEqual(data.subCard("Knights#Dame Sylvia", language: 0)?.text, "+2 Coin", "without the next Knight's cost")
        XCTAssertEqual(data.subCard("Knights#Dame Sylvia", language: 1)?.text, "+2 Coin", "English where German has no parts")
    }

    /// A tap on the picture flips through the pile, or else through the card's group, cheapest first (#83).
    func testTheSheetFlipsThroughPileAndGroup() {
        XCTAssertEqual(data.flipItems("Page", hasPicture: { $0 == "Hero" }), ["Page", "Treasure Hunter", "Warrior", "Hero", "Champion"])
        XCTAssertEqual(data.flipItems("Page", hasPicture: { _ in false }), ["Page"], "no pictures, nothing to flip")
        XCTAssertEqual(data.flipItems("Hermit", hasPicture: { _ in true }), ["Madman", "Hermit"], "the sheet starts at Hermit itself")
    }

    /// The Boons and Hexes decks show their cards' pictures and flip through them (they had no picture at all).
    func testBoonsAndHexesDecksAreTheirCards() {
        let boons = data.pileMembers("@Boons")
        XCTAssertEqual(boons.count, 12)
        XCTAssertTrue(boons.contains("The Earth's Gift"))
        XCTAssertEqual(data.pileMembers("@Hexes").count, 12)
        XCTAssertTrue(data.pileMembers("@Hexes").contains("Misery"))
        XCTAssertEqual(data.flipItems("The Earth's Gift", hasPicture: { _ in true }), boons)
        XCTAssertEqual(data.flipItems("The Earth's Gift", hasPicture: { _ in false }), ["The Earth's Gift"])
        XCTAssertEqual(data.flipItems("Village", hasPicture: { _ in false }), ["Village"])
        XCTAssertFalse(data.flipItems("Acolyte", hasPicture: { _ in true }).contains("Augurs"), "the pile is no card of its own")
        XCTAssertEqual(data.flipItems("Encampment - Plunder", hasPicture: { _ in false }), ["Encampment", "Plunder"])
    }

    func testPhotoItemsPutThePilesOwnPictureFirst() {
        XCTAssertEqual(data.photoItems("Village", hasPicture: { _ in true }), ["Village"])
        XCTAssertEqual(data.photoItems("Catapult - Rocks", hasPicture: { _ in false }), ["Catapult", "Rocks"])
        XCTAssertEqual(data.photoItems("Catapult - Rocks", hasPicture: { $0 == "Catapult - Rocks" }),
                       ["Catapult - Rocks", "Catapult", "Rocks"])
    }
}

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
    static let data = CardData.load()
    var data: CardData { Self.data }

    func engine(_ change: (inout Settings) -> Void = { _ in }, seed: UInt64 = 1) -> Randomizer<SeededGenerator> {
        var settings = Settings()
        settings.owned = Set(data.boxes.map(\.id))
        change(&settings)
        return Randomizer(data: data, settings: settings, rng: SeededGenerator(state: seed))
    }

    // MARK: data

    func testCardDataLoads() {
        XCTAssertGreaterThan(data.cards.count, 800)
        XCTAssertEqual(data.boxes.count, 20)
        XCTAssertGreaterThan(data.official.count, 200)
        XCTAssertTrue(data.official.contains { $0.colony })
    }

    /// Arcana's previewed cards can be drawn: seventeen kingdom cards; Witch's Apprentice's two starting cards, the four
    /// Learning cards' Studies and Cart, which are not in the supply; and eleven Projects (owner 2026-12-21 to 2026-12-25).
    func testArcanaIsInTheDraw() {
        let keys = data.cardKeys(inBox: "arcana")
        XCTAssertEqual(keys.filter { data.cards[$0]?.k == "K" }.count, 17)
        XCTAssertEqual(keys.filter { data.cards[$0]?.k == "X" }.count, 7)   // Witch's Tower, Herb Garden, the four Studies and Cart
        XCTAssertEqual(keys.filter { data.cards[$0]?.k == "L" }.count, 11)
        XCTAssertEqual(data.boxes.map(\.id).suffix(2), ["arcana", "fan"])   // after the others: share codes number boxes by place
    }

    func testFanCardsAreDealtOnlyWhenChosen() {
        XCTAssertTrue(engine { $0.owned = Settings().owned }.boxCards("fan").isEmpty)
        XCTAssertEqual(engine { $0.owned = ["fan"] }.boxCards("fan"), ["Archivist (Fan)"])
        XCTAssertEqual(data.cards["Archivist (Fan)"]?.q, 4)   // after the cards codes already shared know
    }

    func testEveryBoxCardExists() {
        for box in data.boxes {
            for key in data.cardKeys(inBox: box.id) { XCTAssertNotNil(data.cards[key], "\(box.id): \(key)") }
        }
    }

    func testStringsAreLocalized() {
        for key in ["kingdomT", "newKingdom", "notEnough", "r_buy"] + GameMode.ids.map({ "mode.\($0).n" }) {
            XCTAssertNotEqual(t(key), key)
        }
        XCTAssertTrue(t("drawN", ["n": "3"]).contains("3"))
    }

    // MARK: collection

    func testNoOwnedBoxesDealsNothing() {
        var engine = self.engine { $0.owned = [] }
        XCTAssertTrue(engine.ownedBoxes().isEmpty)
        XCTAssertThrowsError(try engine.deal(boxes: [])) { XCTAssertEqual($0 as? DealError, .notEnough) }
    }

    func testWheelRangeIsClamped() {
        XCTAssertEqual(engine { $0.owned = ["dominion", "intrigue"] }.wheelRange(), 1...2)
        XCTAssertEqual(engine { $0.minBoxes = 4; $0.maxBoxes = 3 }.wheelRange(), 3...3)
    }

    func testEditionsAndPromos() {
        let first = engine { $0.editions["dominion"] = ["1"] }.boxCards("dominion")
        XCTAssertTrue(first.contains("Chancellor"))
        XCTAssertFalse(first.contains("Sentry"))
        let promos = engine { $0.promos = ["Church"] }.boxCards("promo")
        XCTAssertEqual(promos, ["Church"])
    }

    // MARK: dealing

    /// The wheel landing on 1 with a box of five kingdom cards drawn alone: another box joins, so Go deals (owner 2026-12-21).
    func testASmallBoxGetsCompany() throws {
        let kingdomCards = data.cardKeys(inBox: "arcana").filter { data.cards[$0]?.k == "K" }
        for seed in 1...40 {
            var engine = engine({
                $0.owned = ["arcana", "dominion"]
                $0.blocked = Array(kingdomCards.dropFirst(5))
            }, seed: UInt64(seed))
            let boxes = engine.drawBoxes(1)
            XCTAssertEqual(boxes.count, boxes.first == "arcana" ? 2 : 1)
            XCTAssertGreaterThanOrEqual(Set(engine.pool(boxes).kingdom).count, 10)
            XCTAssertNoThrow(try engine.deal(boxes: boxes))
        }
    }

    func testEveryModeDealsValidKingdoms() throws {
        for mode in GameMode.ids {
            var engine = self.engine({ $0.mode = mode }, seed: UInt64(mode.count))
            for _ in 0..<150 {
                let count = Int.random(in: 1...3, using: &engine.rng)
                let boxes = engine.drawBoxes(count)
                let (kingdom, note) = try engine.deal(boxes: boxes)
                // two recommended kingdoms (Approaching Army) list an eleventh pile
                XCTAssertEqual(Set(kingdom.supply).count, kingdom.supply.count, mode)
                XCTAssertTrue((10...(mode == "official" ? 11 : 10)).contains(kingdom.supply.count), mode)
                XCTAssertTrue(kingdom.supply.allSatisfy { engine.isKingdom($0) }, mode)
                XCTAssertFalse(kingdom.supply.contains { kingdom.landscapes.contains($0) }, mode)
                if note == nil { checkModeHolds(kingdom, engine) }
                if mode == "landscape" { XCTAssertEqual(kingdom.landscapes.count, min(4, engine.pool(boxes).landscapes.count)) }
                if mode == "official" { XCTAssertNotNil(kingdom.recommended) }
                if mode == "colony" { XCTAssertTrue(kingdom.colony) }
                if mode == "cursed" { XCTAssertEqual(kingdom.start, "curse") }
            }
        }
    }

    /// Every card keeps the dealt mode's types, costs and rules.
    func checkModeHolds(_ kingdom: Kingdom, _ engine: Randomizer<SeededGenerator>) {
        let mode = GameMode.named(kingdom.mode ?? "normal", customTypes: [])
        for key in kingdom.supply {
            if !mode.types.isEmpty { XCTAssertTrue(mode.types.contains { engine.has(key, $0) }, "\(mode.id): \(key)") }
            XCTAssertGreaterThanOrEqual(engine.effectiveCost(key), mode.costMin ?? Int.min, mode.id)
            XCTAssertLessThanOrEqual(engine.effectiveCost(key), mode.costMax ?? Int.max, mode.id)
            XCTAssertFalse(mode.noAttacks && engine.has(key, "Attack"), mode.id)
        }
        XCTAssertTrue(engine.unmetRules(kingdom.supply, extra: mode.rules).isEmpty, mode.id)
    }

    /// "When you trash this, … put it into your hand" (Frontier, Fortress) trashes nothing from the hand.
    func testOnlyTrashersMeetTheTrashRules() {
        for rule in ["trash", "trashCurse"] {
            for key in ["Frontier", "Fortress"] { XCTAssertFalse(engine().meets(rule, key), "\(rule): \(key)") }
            for key in ["Chapel", "Raze"] { XCTAssertTrue(engine().meets(rule, key), "\(rule): \(key)") }
        }
    }

    func testEachKingdomRuleHolds() throws {
        for rule in ["buy", "village", "trash", "draw", "spread"] {
            // without the seen rotation: late in a rotation too few fresh cards may be left, then the note says so
            var engine = self.engine { $0.rules = [rule]; $0.noRepeat = false }
            for _ in 0..<100 {
                let (kingdom, note) = try engine.deal(boxes: engine.ownedBoxes())
                XCTAssertNil(note, rule)
                XCTAssertEqual(engine.unmetRules(kingdom.supply), [], rule)
            }
        }
    }

    func testDrawnBoxesEachGiveACard() throws {
        var engine = self.engine()
        for _ in 0..<200 {
            let boxes = engine.drawBoxes(3)
            let (kingdom, _) = try engine.deal(boxes: boxes)
            for box in boxes { XCTAssertTrue(kingdom.supply.contains { engine.boxCards(box).contains($0) }, box) }
        }
    }

    func testNoRepeatsUntilEveryCardWasDealt() throws {
        var engine = self.engine { $0.owned = ["dominion"]; $0.editions["dominion"] = ["2"]; $0.maxLandscapes = 0 }
        let cards = engine.pool(["dominion"]).kingdom
        var dealt: [String] = []
        for _ in 0..<(cards.count / 10) { dealt += try engine.deal(boxes: ["dominion"]).0.supply }
        XCTAssertEqual(Set(dealt).count, dealt.count)
    }

    func testExtrasAreFilled() throws {
        var engine = self.engine()
        var kingdom = Kingdom(boxes: ["cornucopia", "dominion"], supply: [], landscapes: ["Way of the Mouse"])
        kingdom.supply = ["Young Witch", "Ferryman", "Riverboat", "Druid", "Village", "Smithy", "Market", "Mine", "Chapel", "Cellar"]
        engine.resolve(&kingdom, pool: engine.pool(kingdom.boxes), fresh: true)
        let bane = try XCTUnwrap(kingdom.bane)
        XCTAssertFalse(kingdom.supply.contains(bane))
        XCTAssertTrue(engine.plainCost(bane, ["2", "3"]))
        XCTAssertTrue(engine.plainCost(try XCTUnwrap(kingdom.ferry), ["3", "4"]))
        XCTAssertTrue(engine.plainCost(try XCTUnwrap(kingdom.river), ["5"]))
        XCTAssertTrue(engine.plainCost(try XCTUnwrap(kingdom.mouse), ["2", "3"]))
        XCTAssertEqual(kingdom.boons.count, 3)
    }

    // MARK: replace and block

    func testReplaceKeepsTenDifferentCards() throws {
        var engine = self.engine()
        let (kingdom, _) = try engine.deal(boxes: ["dominion", "seaside"])
        let old = kingdom.supply[0]
        let new = try XCTUnwrap(engine.replace(old, in: kingdom))
        XCTAssertFalse(new.supply.contains(old))
        XCTAssertEqual(Set(new.supply).count, 10)
    }

    func testBlockedCardsNeverAppear() throws {
        let blocked = Array(self.engine().pool(["dominion"]).kingdom.prefix(15))
        var engine = self.engine { $0.blocked = blocked }
        for _ in 0..<50 {
            let (kingdom, _) = try engine.deal(boxes: ["dominion", "intrigue"])
            XCTAssertTrue(kingdom.supply.allSatisfy { !blocked.contains($0) })
        }
    }

    // MARK: storage

    func testOlderFilesStillLoad() throws {
        let settings = try JSONDecoder().decode(Settings.self, from: Data(#"{"owned":["dominion"],"players":4}"#.utf8))
        XCTAssertEqual(settings.players, 4)
        XCTAssertEqual(settings.mode, "normal")
        let old = #"{"boxes":["dominion"],"supply":["Village"],"landscapes":[]}"#
        let kingdom = try JSONDecoder().decode(Kingdom.self, from: Data(old.utf8))
        XCTAssertEqual(kingdom.supply, ["Village"])
        XCTAssertTrue(kingdom.locked.isEmpty)
    }

    func testSettingsAndHistorySurviveARestart() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let first = AppModel(data: data, directory: dir)
        first.settings.owned = ["dominion"]
        first.deal(boxes: ["dominion"])
        first.save()
        let second = AppModel(data: data, directory: dir)
        XCTAssertEqual(second.settings.owned, ["dominion"])
        XCTAssertEqual(second.history, first.history)
        XCTAssertEqual(second.seen, first.seen)
        XCTAssertEqual(second.currentGameID, first.history.first?.id)
        try? FileManager.default.removeItem(at: dir)
    }

    func testDeletingGamesWithoutResultKeepsFavourites() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let model = AppModel(data: data, directory: dir)
        let kingdom = Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: [])
        model.history = [Game(kingdom: kingdom), Game(kingdom: kingdom, favorite: true), Game(kingdom: kingdom)]
        XCTAssertEqual(model.gamesWithoutResult.count, 2)
        XCTAssertEqual(model.deleteGamesWithoutResult(), 2)
        XCTAssertEqual(model.history.map(\.favorite), [true])
        try? FileManager.default.removeItem(at: dir)
    }

    func testDeletingGamesWithoutResultKeepsTheKingdomOnTheTable() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let model = AppModel(data: data, directory: dir)
        let kingdom = Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: [])
        let table = Game(kingdom: kingdom)
        model.history = [table, Game(kingdom: kingdom), Game(kingdom: kingdom, favorite: true)]
        model.currentGameID = table.id
        XCTAssertEqual(model.gamesWithoutResult.count, 1)
        XCTAssertEqual(model.deleteGamesWithoutResult(), 1)
        XCTAssertEqual(model.currentGame?.id, table.id)
        XCTAssertEqual(model.history.count, 2)
        try? FileManager.default.removeItem(at: dir)
    }

    // MARK: choose myself

    func testPickedCardsAreDealtAndTheRestFilled() throws {
        var engine = engine()
        let pool = engine.pool(["dominion"])
        let ten = Array(pool.kingdom.prefix(10)), land = Array(engine.pool(["adventures"]).landscapes.prefix(1))
        let (all, _) = try engine.deal(boxes: ["dominion", "adventures"], keepSupply: ten, keepLandscapes: land, manual: true, exactLandscapes: true)
        XCTAssertEqual(Set(all.supply), Set(ten))
        XCTAssertEqual(all.landscapes, land)
        XCTAssertTrue(all.locked.isEmpty)
        let three = Array(ten.prefix(3))
        let (some, _) = try engine.deal(boxes: ["dominion"], keepSupply: three, manual: true, exactLandscapes: true)
        XCTAssertEqual(some.supply.count, 10)
        XCTAssertTrue(Set(three).isSubset(of: some.supply))
        XCTAssertTrue(some.landscapes.isEmpty)
    }
}

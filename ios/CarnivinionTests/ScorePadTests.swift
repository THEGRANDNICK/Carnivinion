import Testing
@testable import Carnivinion

/// The score pad: base cards always, the kingdom's Victory cards only when they are in it, VP tokens on top.
struct ScorePadTests {
    private func kingdom(_ supply: [String], colony: Bool = false) -> Kingdom {
        var kingdom = Kingdom(boxes: ["dominion"], supply: supply, landscapes: [])
        kingdom.colony = colony
        return kingdom
    }

    @Test func provincesDukeAndGardensAddUp() {
        let k = kingdom(["Duke", "Gardens", "Village"])
        let counts: [ScorePad.Input: Int] = [.card("Province"): 3, .card("Duchy"): 2, .card("Duke"): 1, .card("Gardens"): 1,
                                             .cardsTotal: 34]
        // 18 (Provinces) + 6 (Duchies) + 2 (Duke) + 3 (Gardens)
        #expect(ScorePad.total(counts, kingdom: k) == 29)
    }

    @Test func aCardNotInTheKingdomAddsNothing() {
        let counts: [ScorePad.Input: Int] = [.card("Duchy"): 2, .card("Duke"): 1, .card("Colony"): 1]
        #expect(ScorePad.total(counts, kingdom: kingdom(["Village"])) == 6)
        #expect(!ScorePad.inputs(for: kingdom(["Village"])).contains(.card("Duke")))
    }

    @Test func cursesSubtractAndTokensAdd() {
        let counts: [ScorePad.Input: Int] = [.card("Estate"): 3, .card("Curse"): 5, .vpTokens: 4]
        #expect(ScorePad.total(counts, kingdom: kingdom(["Village"])) == 2)
    }

    @Test func asksOnlyForWhatTheKingdomNeeds() {
        #expect(ScorePad.inputs(for: kingdom(["Village"])) == [.card("Estate"), .card("Duchy"), .card("Province"), .card("Curse"),
                                                                .vpTokens])
        let inputs = ScorePad.inputs(for: kingdom(["Gardens", "Feodum", "Great Hall"], colony: true))
        #expect(inputs == [.card("Estate"), .card("Duchy"), .card("Province"), .card("Colony"), .card("Gardens"), .card("Feodum"),
                           .card("Great Hall"), .card("Curse"), .cardsTotal, .silvers, .vpTokens])
    }

    @Test func countedCardsRoundDown() {
        let k = kingdom(["Vineyard", "Silk Road", "Fairgrounds", "Harem"], colony: true)
        let counts: [ScorePad.Input: Int] = [.card("Colony"): 1, .card("Estate"): 3, .card("Vineyard"): 2, .card("Silk Road"): 1,
                                             .card("Fairgrounds"): 1, .card("Harem"): 2, .actionCards: 7, .differentCards: 14]
        // Colony 10 + Estates 3 + Harems 4 + Vineyards 2×2 + Silk Road 10 Victory cards / 4 = 2 + Fairgrounds 2×2
        #expect(ScorePad.total(counts, kingdom: k) == 27)
    }

    @Test func cardsThatComeWithAPileAreCounted() {
        let k = kingdom(["Shepherd", "Forts", "Odysseys", "Joust", "Silk Road"])
        let inputs = ScorePad.inputs(for: k)
        #expect(inputs.contains(.card("Pasture")) && inputs.contains(.card("Stronghold")) && inputs.contains(.golds))
        #expect(!ScorePad.inputs(for: kingdom(["Village"])).contains(.card("Pasture")))
        let counts: [ScorePad.Input: Int] = [.card("Estate"): 3, .card("Pasture"): 2, .card("Stronghold"): 1,
                                             .card("Distant Shore"): 1, .card("Demesne"): 1, .golds: 3, .card("Silk Road"): 1]
        // Estates 3 + Pastures 2×3 + Stronghold 2 + Distant Shore 2 + Demesne 3 + Silk Road 9 Victory cards / 4 = 2
        #expect(ScorePad.total(counts, kingdom: k) == 18)
    }
}

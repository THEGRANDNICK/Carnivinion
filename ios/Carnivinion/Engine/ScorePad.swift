import Foundation

/// Counts a player's victory points from what they have at the end: the base cards, the kingdom's Victory cards
/// and VP tokens. Asks only for what the kingdom needs (e.g. the cards in the deck only when Gardens is in it).
enum ScorePad {
    /// One number the player enters.
    enum Input: Hashable {
        /// How many of this card the player has.
        case card(String)
        case cardsTotal, actionCards, silvers, golds, differentCards, vpTokens
    }

    /// Kingdom cards worth a fixed number of VP each.
    static let fixed: [String: Int] = ["Great Hall": 1, "Mill": 1, "Harem": 2, "Nobles": 2, "Island": 2, "Tunnel": 2,
                                       "Farmland": 2, "Cemetery": 2, "Distant Lands": 4, "Stronghold": 2, "Distant Shore": 2]
    /// Kingdom cards whose worth depends on the deck.
    static let counted: Set<String> = ["Gardens", "Duke", "Vineyard", "Silk Road", "Feodum", "Fairgrounds", "Marchland",
                                       "Pasture", "Demesne"]
    /// The count some of them need besides the cards themselves.
    static let needs: [String: Input] = ["Gardens": .cardsTotal, "Vineyard": .actionCards, "Feodum": .silvers,
                                         "Fairgrounds": .differentCards, "Demesne": .golds]
    /// Victory cards that come with a kingdom pile: Shepherd's Pastures, the Forts' Strongholds,
    /// the Odysseys' Distant Shores and Joust's Demesne.
    static let brought: [String: String] = ["Shepherd": "Pasture", "Forts": "Stronghold", "Odysseys": "Distant Shore",
                                            "Joust": "Demesne"]

    /// The kingdom's own Victory cards this pad knows, in kingdom order.
    static func victoryCards(in kingdom: Kingdom) -> [String] {
        var seen = Set<String>()
        return kingdom.inGame.flatMap { [$0] + [brought[$0]].compactMap { $0 } }
            .filter { (fixed[$0] != nil || counted.contains($0)) && seen.insert($0).inserted }
    }

    /// What to ask for, in order: base cards, the kingdom's Victory cards, Curses, the counts they need, VP tokens.
    static func inputs(for kingdom: Kingdom) -> [Input] {
        let cards = victoryCards(in: kingdom)
        var keys: [String] = ["Estate", "Duchy", "Province"]
        if kingdom.colony { keys.append("Colony") }
        keys += cards + ["Curse"]
        let extra: [Input] = [.cardsTotal, .actionCards, .silvers, .golds, .differentCards].filter { input in
            cards.contains { needs[$0] == input }
        }
        return keys.map { Input.card($0) } + extra + [Input.vpTokens]
    }

    /// The player's points. Counts for inputs the kingdom does not ask for are ignored.
    static func total(_ counts: [Input: Int], kingdom: Kingdom) -> Int {
        let asked = inputs(for: kingdom)
        let n = { (input: Input) -> Int in asked.contains(input) ? counts[input] ?? 0 : 0 }
        let card = { (key: String) -> Int in n(.card(key)) }
        // every card the pad counts is a Victory card, except the Curse
        let victory = asked.reduce(0) { sum, input in
            if case .card(let key) = input, key != "Curse" { return sum + n(input) }
            return sum
        }
        let base: [Int] = [card("Estate"), 3 * card("Duchy"), 6 * card("Province"), 10 * card("Colony"), -card("Curse")]
        let counted: [Int] = [card("Gardens") * (n(.cardsTotal) / 10), card("Duke") * card("Duchy"),
                              card("Vineyard") * (n(.actionCards) / 3), card("Silk Road") * (victory / 4),
                              card("Feodum") * (n(.silvers) / 3), card("Fairgrounds") * 2 * (n(.differentCards) / 5),
                              card("Marchland") * (victory / 3), card("Pasture") * card("Estate"),
                              card("Demesne") * n(.golds)]
        let fixedPoints = fixed.reduce(0) { $0 + $1.value * card($1.key) }
        return base.reduce(0, +) + counted.reduce(0, +) + fixedPoints + n(.vpTokens)
    }
}

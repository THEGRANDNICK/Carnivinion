import Foundation

/// One pile on the table: a card, how many of it, and an optional label key (web `pileHTML` input).
struct Pile: Hashable {
    let card: String
    var count = 1
    var label: String?
    /// String key of the name when the pile is no card (Boons deck, a mat or tokens).
    var name: String?
}

/// What lies on the table for a kingdom and a number of players: the web app's `tableHTML` counts.
struct TableSetup {
    let data: CardData
    let kingdom: Kingdom
    let players: Int

    var victoryCount: Int { players == 2 ? 8 : 12 }
    var provinceCount: Int { players == 2 ? 8 : players <= 4 ? 12 : players == 5 ? 15 : 18 }

    private static let sixteen: Set = ["Augurs", "Clashes", "Forts", "Odysseys", "Townsfolk", "Wizards"]
    /// Set-aside extras with more than one copy (web `XC`).
    private static let extraCounts = ["Madman": 10, "Mercenary": 10, "Bat": 10, "Treasure Hunter": 5, "Warrior": 5, "Hero": 5,
                                      "Champion": 5, "Soldier": 5, "Fugitive": 5, "Disciple": 5, "Teacher": 5]

    private func has(_ key: String, _ type: String) -> Bool { data.cards[key]?.t.contains(type) ?? false }

    /// Cards that come with a card in play: the rest of its group (Prizes, Heirlooms, Page → Champion …).
    var extras: [String] {
        var out: [String] = []
        for key in kingdom.piles + [kingdom.ferry, kingdom.mouse, kingdom.river].compactMap({ $0 }) {
            guard let group = data.cards[key]?.g, group != key else { continue }
            for member in data.groups[group] ?? [] where member != key && data.cards[member] != nil && !out.contains(member) {
                out.append(member)
            }
        }
        return out
    }

    private var heirlooms: [String] { extras.filter { has($0, "Heirloom") } }

    func size(of key: String) -> Int {
        if Self.sixteen.contains(key) { return 16 }
        if key == "Knights" { return 10 }
        if key == "Castles" { return 8 }
        return has(key, "Victory") ? victoryCount : 10
    }

    /// Kingdom piles with their sizes, in the order given.
    func kingdomPiles(_ order: [String]) -> [Pile] { order.map { Pile(card: $0, count: size(of: $0)) } }

    /// Treasure, Victory and Curse piles of the basic supply.
    var basePiles: [Pile] {
        let copper = max(0, 60 - (7 - heirlooms.count) * players)
        var piles = [Pile(card: "Copper", count: copper), Pile(card: "Silver", count: kingdom.start == "silver" ? 40 - players : 40),
                     Pile(card: "Gold", count: 30)]
        if kingdom.colony { piles.append(Pile(card: "Platinum", count: 12)) }
        if kingdom.piles.contains(where: { data.cards[$0]?.p != nil }) { piles.append(Pile(card: "Potion", count: 16)) }
        piles += [Pile(card: "Estate", count: victoryCount), Pile(card: "Duchy", count: victoryCount),
                  Pile(card: "Province", count: provinceCount)]
        if kingdom.colony { piles.append(Pile(card: "Colony", count: victoryCount)) }
        piles.append(Pile(card: "Curse", count: 10 * (players - 1)))
        return piles
    }

    /// Everything beside the supply: set-aside cards, Druid's Boons, Shelters, group extras.
    var aside: [Pile] {
        var piles: [Pile] = []
        if let ferry = kingdom.ferry { piles.append(Pile(card: ferry, count: 10, label: "ferry")) }
        if let mouse = kingdom.mouse { piles.append(Pile(card: mouse, label: "mouse")) }
        if let river = kingdom.river { piles.append(Pile(card: river, label: "river")) }
        piles += kingdom.boons.map { Pile(card: $0, label: "druid") }
        if kingdom.shelters { piles += ["Necropolis", "Hovel", "Overgrown Estate"].map { Pile(card: $0, count: players) } }
        piles += extras.filter { !has($0, "Heirloom") }.map { Pile(card: $0, count: Self.extraCounts[$0] ?? 1) }
        let flags = Set(setupFlags)
        // Cart shows no number: its pile size is not previewed yet
        let decks: [(String, Int)] = [("ruins", 10 * (players - 1)), ("spoils", 15), ("horse", 30), ("cart", 1), ("loot", 30),
                                      ("wish", 12), ("imp", 13), ("ghost", 6)]
        for (flag, count) in decks where flags.contains(flag) {
            piles.append(Pile(card: flag == "ruins" ? "Ruins" : flag.prefix(1).uppercased() + flag.dropFirst(), count: count))
        }
        if flags.contains("boons") {
            piles += [Pile(card: "@Boons", count: 12, name: "boonsDeck"), Pile(card: "Will-o'-Wisp", count: 12)]
        }
        if flags.contains("hexes") { piles.append(Pile(card: "@Hexes", count: 12, name: "hexesDeck")) }
        return piles
    }

    // MARK: setup notes (web `setupNotes`)

    private var everything: [String] {
        kingdom.piles + kingdom.landscapes + [kingdom.ally, kingdom.prophecy, kingdom.ferry, kingdom.mouse, kingdom.river].compactMap { $0 }
    }

    /// Mats, tokens and piles the cards in play need, as `note.<key>` / `mat.<key>` keys, in the web app's order.
    var setupFlags: [String] {
        let cards = everything
        let text = (cards + extras).map { data.cards[$0]?.d.first.flatMap { $0 } ?? "" }.joined(separator: " \n ")
        let found = { (pattern: String) in text.range(of: pattern, options: .regularExpression) != nil }
        let any = { (type: String) in cards.contains { has($0, type) } }
        var flags: [String] = []
        let checks: [(String, Bool)] = [
            ("heirloom", !heirlooms.isEmpty), ("ruins", any("Looter")), ("spoils", found("Spoils")), ("horse", found(#"\bHorses?\b"#)),
            ("cart", found(#"\bCarts?\b"#)), ("loot", found(#"\bLoot\b"#)), ("wish", found(#"\bWish\b"#)),
            ("boons", any("Fate") || found(#"\bBoons?\b"#)),
            ("hexes", any("Doom") || found(#"\bHex(es)?\b"#)), ("imp", found(#"\bImp\b"#)), ("ghost", found(#"\bGhost\b"#)),
            ("villagers", found("Villagers?")), ("coffers", found("Coffers?")),
            ("debt", cards.contains { data.cards[$0]?.dc != nil } || found(#"\bDebt\b"#)),
            ("vp", found(#"\+\d+\s?<\*?VP\*?>|<\*?VP\*?> tokens?|VP token"#)), ("tavern", found("Tavern")), ("exile", found("Exile")),
            ("favors", found("Favors?")), ("sun", kingdom.prophecy != nil), ("trade", found("Trade Route")),
            ("native", found("Native Village mat")), ("island", found("Island mat")), ("pirateship", found("Pirate Ship mat")),
            ("projects", any("Project"))
        ]
        for (flag, needed) in checks where needed { flags.append(flag) }
        for card in cards + extras {
            for token in Self.adventureTokens[card] ?? [] where !flags.contains(token) { flags.append(token) }
        }
        if kingdom.supply.contains("Black Market") { flags.append("blackmarket") }
        return flags
    }

    /// Adventures tokens each player takes (web `ADVT`).
    private static let adventureTokens: [String: [String]] = [
        "Bridge Troll": ["advminuscoin"], "Ball": ["advminuscoin"], "Ranger": ["advjourney"], "Giant": ["advjourney"],
        "Pilgrimage": ["advjourney"], "Borrow": ["advminuscard"], "Raid": ["advminuscard"], "Relic": ["advminuscard"],
        "Ferry": ["advminuscost"], "Plan": ["advtrashing"], "Inheritance": ["advestate"], "Lost Arts": ["advaction"],
        "Seaway": ["advbuy"], "Pathfinding": ["advcard"], "Training": ["advcoin"], "Teacher": ["advcard", "advaction", "advbuy", "advcoin"]
    ]

    /// Mats and token supplies on the table: one mat per player, tokens as one pile.
    static let mats: [String: Bool] = [
        "villagers": false, "coffers": false, "debt": false, "vp": false, "tavern": true, "exile": true, "favors": false, "sun": false,
        "trade": true, "native": true, "island": true, "adv": false, "advcard": false, "advaction": false, "advbuy": false,
        "advcoin": false, "advminuscard": false, "advminuscoin": false, "advminuscost": false, "advtrashing": false,
        "advestate": false, "advjourney": false, "pirateship": true, "projects": false, "blackmarket": false
    ]

    var matPiles: [Pile] {
        setupFlags.filter { Self.mats[$0] != nil }.map { key in
            Pile(card: "@mat:" + key, count: Self.mats[key] == true ? players : 0, name: "mat." + key)
        }
    }

    /// The setup notes of the list view as string keys with their values, in the web app's order.
    var notes: [(key: String, values: [String: String])] {
        let victory = "\(victoryCount)"
        let copper = "\(max(0, 60 - (7 - heirlooms.count) * players))"
        var out: [(key: String, values: [String: String])] = [("supplyLine", [
            "N": "\(players)", "v": victory, "prov": "\(provinceCount)", "curse": "\(10 * (players - 1))", "copper": copper,
            "col": kingdom.colony ? "colPart" : "", "plat": kingdom.colony ? "platPart" : ""
        ])]
        if kingdom.piles.contains(where: { has($0, "Victory") }) { out.append(("vicPiles", ["v": victory])) }
        if kingdom.colony { out.append(("colony", [:])) }
        if kingdom.shelters { out.append(("shelters", [:])) }
        if kingdom.piles.contains(where: { data.cards[$0]?.p != nil }) { out.append(("potion", [:])) }
        out += setupFlags.map { ("note." + $0, ["n": "\(10 * (players - 1))"]) }
        return out
    }

    /// What each player starts with: Heirlooms replace Coppers, the mode can add Silver or Curses.
    var startDeck: [Pile] {
        var piles = [Pile(card: "Copper", count: 7 - heirlooms.count)] + heirlooms.map { Pile(card: $0) }
        if kingdom.start == "silver" { piles.append(Pile(card: "Silver")) }
        if kingdom.start == "curse" {
            piles.append(Pile(card: "Curse", count: 3))
        } else if kingdom.shelters {
            piles += ["Necropolis", "Hovel", "Overgrown Estate"].map { Pile(card: $0) }
        } else {
            piles.append(Pile(card: "Estate", count: 3))
        }
        return piles
    }
}

/// The fortune wheel's numbers (web `wheelSegments`).
enum Wheel {
    /// The range repeated a whole number of times, at least eight segments.
    static func segments(_ values: [Int]) -> [Int] {
        guard !values.isEmpty else { return [] }
        let rounds = (8 + values.count - 1) / values.count
        return Array(repeating: values, count: max(1, rounds)).flatMap { $0 }
    }
}

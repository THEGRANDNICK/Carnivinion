import Foundation

/// One pile on the table: a card, how many of it, and an optional label key (web `pileHTML` input).
struct Pile: Hashable {
    let card: String
    var count = 1
    var label: String?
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
        if kingdom.inGame.contains(where: { has($0, "Looter") }) { piles.append(Pile(card: "Ruins", count: 10 * (players - 1))) }
        return piles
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

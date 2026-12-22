import Foundation

/// A card the players made themselves (web `ST.custom`). Same field names as the web, so its
/// carnivinion-custom.json loads here and back.
struct CustomCard: Codable, Equatable, Identifiable {
    var id: String
    var n: String
    /// Cost as typed; the web stores the field's text, older entries a number.
    var c: String
    var t: [String]
    var d: String

    /// The types offered in the editor (web `CTYPES`).
    static let types = ["Action", "Treasure", "Victory", "Attack", "Reaction", "Duration", "Night", "Reserve",
                        "Event", "Project", "Way", "Landmark"]
    /// A custom card with one of these is a landscape (web `LANDTYPES`).
    static let landscapeTypes = ["Event", "Project", "Way", "Landmark", "Trait"]

    var key: String { "custom:" + id }

    init(id: String, n: String, c: String, t: [String], d: String) {
        self.id = id
        self.n = n
        self.c = c
        self.t = t
        self.d = d
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(String.self, forKey: .id)
        n = try box.decodeIfPresent(String.self, forKey: .n) ?? ""
        c = (try? box.decode(String.self, forKey: .c)) ?? (try? box.decode(Int.self, forKey: .c)).map(String.init) ?? ""
        t = try box.decodeIfPresent([String].self, forKey: .t) ?? []
        d = try box.decodeIfPresent(String.self, forKey: .d) ?? ""
    }

    /// A new id like the web's `'c' + Date.now().toString(36)`.
    static func newID(at date: Date = Date()) -> String {
        "c" + String(Int64((date.timeIntervalSince1970 * 1000).rounded()), radix: 36)
    }
}

extension CardData {
    /// The card data with the custom cards as the box "custom" at the end (web `registerCustom`).
    func adding(_ custom: [CustomCard], boxName: [String?]) -> CardData {
        guard !custom.isEmpty else { return self }
        var cards = self.cards
        var keys: [String] = []
        for entry in custom {
            let land = entry.t.contains { CustomCard.landscapeTypes.contains($0) }
            cards[entry.key] = Card(n: [entry.n, entry.n], d: [entry.d, entry.d], x: nil, t: entry.t.isEmpty ? ["Action"] : entry.t,
                                    k: land ? "L" : "K", c: entry.c, p: nil, dc: nil, g: nil, q: nil)
            if !keys.contains(entry.key) { keys.append(entry.key) }
        }
        let box = Box(id: "custom", n: boxName, e: ["1": keys])
        return CardData(cards: cards, boxes: boxes.filter { $0.id != "custom" } + [box], types: types, official: official,
                        groups: groups, expAlias: expAlias)
    }
}

/// The card catalog in three parts, like the web's cards page.
struct CatalogSections: Equatable {
    var kingdom: [String] = []
    var landscapes: [String] = []
    var nonSupply: [String] = []

    var all: [String] { kingdom + landscapes + nonSupply }
}

extension Randomizer {

    /// The cards page (web `renderCards`): "owned", "all" or one box id, narrowed by a name in any language,
    /// each part sorted by cost, then name.
    func catalog(_ filter: String, query: String, name: (String) -> String) -> CatalogSections {
        var keys: [String]
        switch filter {
        case "owned": keys = ownedBoxes().flatMap(boxCards)
        case "all": keys = data.boxes.flatMap { box in box.e.keys.sorted().flatMap { box.e[$0] ?? [] } }
        default: keys = Array(data.cardKeys(inBox: filter))
        }
        var added = Set<String>()
        keys = keys.filter { data.cards[$0] != nil && added.insert($0).inserted }
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty { keys = keys.filter { data.cards[$0]?.n.contains { $0?.localizedCaseInsensitiveContains(q) ?? false } ?? false } }
        let kind = { (key: String) in data.cards[key]?.k ?? "" }
        return CatalogSections(kingdom: byCost(keys.filter { kind($0) == "K" }, name: name),
                               landscapes: byCost(keys.filter { !["K", "X"].contains(kind($0)) }, name: name),
                               nonSupply: byCost(keys.filter { kind($0) == "X" }, name: name))
    }

    /// Cost first (coins, debt, potion), then the name.
    func byCost(_ keys: [String], name: (String) -> String) -> [String] {
        keys.sorted { a, b in
            let ca = data.cards[a]?.costKey ?? 0, cb = data.cards[b]?.costKey ?? 0
            return ca != cb ? ca < cb : name(a).localizedCompare(name(b)) == .orderedAscending
        }
    }

    /// The cards that can take a card's place on the table (web `pickerSheet`): empty when it is not on it.
    func choices(replacing key: String, in kingdom: Kingdom, name: (String) -> String) -> [String] {
        guard let slot = slot(of: key, in: kingdom) else { return [] }
        return byCost(candidates(for: slot, in: kingdom), name: name)
    }

    /// The rulebooks' kingdoms that can be played with the owned boxes (web `officialFits` over `ownedBoxes`).
    func recommendedForCollection() -> [RecommendedKingdom] {
        let owned = ownedBoxes()
        return data.official.filter { recommendedFits($0, boxes: owned) }
    }
}

extension CardData {
    /// Piles of differently named cards that have no card data of their own; a picture of one is
    /// stored as "Knights#Dame Anna" (web `VIRT`).
    static let virtualPiles = [
        "Knights": ["Dame Anna", "Dame Josephine", "Dame Molly", "Dame Natalie", "Dame Sylvia",
                    "Sir Bailey", "Sir Destry", "Sir Martin", "Sir Michael", "Sir Vander"],
        "Castles": ["Humble Castle", "Crumbling Castle", "Small Castle", "Haunted Castle", "Opulent Castle",
                    "Sprawling Castle", "Grand Castle", "King's Castle"]
    ]

    /// Piles whose cards are written in the pile's own text as "<u>Amphora</u>: …" (web `VMETA`).
    static let describedPiles: Set = ["Ruins", "Loot", "Envious / Deluded", "Miserable / Twice Miserable", "Knights"]

    /// The "<u>Name</u>: text" parts of a card text, in order (web `VMETA` `parts`).
    static func parts(_ text: String?) -> [(name: String, text: String)] {
        guard let text, let pattern = try? NSRegularExpression(pattern: "<u>(.*?)</u>:?\\s*([\\s\\S]*?)(?=<left><u>|<u>|$)") else { return [] }
        let ns = text as NSString
        return pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
            (ns.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespaces),
             ns.substring(with: match.range(at: 2))
                .replacingOccurrences(of: "</?left>", with: "", options: .regularExpression)
                // the next card's cost after the text; "+1 Coin" is the text itself
                .replacingOccurrences(of: "\\s*(?<![+\\d])\\d+\\s*Coins?\\s*$", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    /// A described pile's card ("Loot#Amphora"): its name and text in the given language, English where that one lacks it.
    func subCard(_ item: String, language: Int) -> (name: String, text: String)? {
        let bits = item.split(separator: "#", maxSplits: 1).map(String.init)
        guard bits.count == 2, let card = cards[bits[0]] else { return nil }
        let english = Self.parts(card.d.first ?? nil)
        guard let index = english.firstIndex(where: { $0.name == bits[1] }) else { return nil }
        let own = Self.parts(language < card.d.count ? card.d[language] : nil)
        return (own.count == english.count ? own : english)[index]
    }

    /// The cards of these boxes that can have a picture: a pile (Augurs, Castles, Settlers - Bustling Village …)
    /// counts by its cards, which have the pictures (web `expandPhoto`).
    func pictureCards(inBoxes boxes: [String]) -> Set<String> {
        let keys = Set(boxes.flatMap { cardKeys(inBox: $0) }).filter { cards[$0]?.k != "X" }
        return Set(keys.flatMap { key in
            let members = pileMembers(key)
            return members.isEmpty ? [key] : members
        })
    }

    /// The cards in a pile, cheapest first; empty for a card that is no pile (web `pileMembers`).
    func pileMembers(_ key: String) -> [String] {
        if Self.describedPiles.contains(key), case let english = Self.parts(cards[key]?.d.first ?? nil), english.count > 1 {
            return english.map { key + "#" + $0.name }
        }
        if let names = Self.virtualPiles[key] { return names.map { key + "#" + $0 } }
        if let type = Self.decks[key] { return deck(type) }
        guard cards[key]?.g == key, let members = groups[key] else { return [] }
        return members.filter { $0 != key && cards[$0] != nil }
            .sorted { (cards[$0]?.costKey ?? 0, $0) < (cards[$1]?.costKey ?? 0, $1) }
    }

    /// The Boons and Hexes decks on the table: their pile has no card of its own, its cards are the cards of that type.
    static let decks = ["@Boons": "Boon", "@Hexes": "Hex"]

    /// Every card of a deck's type, by name ("The Earth's Gift" …, "Bad Omens" …).
    func deck(_ type: String) -> [String] {
        cards.filter { $0.value.t.contains(type) }.map(\.key).sorted()
    }

    /// What the card sheet flips through: the pile's cards, the pile's own picture first when it has one (web `photoItems`).
    func photoItems(_ key: String, hasPicture: (String) -> Bool) -> [String] {
        let members = pileMembers(key)
        return members.isEmpty ? [key] : (hasPicture(key) ? [key] : []) + members
    }

    /// What a tap on the card sheet's picture flips through: a pile's cards, or else the card's group, cheapest first
    /// (Page → Champion, Hermit and Madman, Tournament and its Prizes, Flag Bearer and Flag …).
    func flipItems(_ key: String, hasPicture: (String) -> Bool) -> [String] {
        let items = photoItems(key, hasPicture: hasPicture)
        // a Boon or a Hex flips through its whole deck
        if items.count == 1, let type = cards[key]?.t.first(where: Self.decks.values.contains) {
            let all = deck(type)
            return all.contains(where: hasPicture) ? all : items
        }
        guard items.count == 1, let group = cards[key]?.g, group != key, let members = groups[group] else { return items }
        let flip = members.filter { $0 != group && cards[$0] != nil }
            .sorted { (cards[$0]?.costKey ?? 0, $0) < (cards[$1]?.costKey ?? 0, $1) }
        // without any picture there is nothing to flip: the sheet keeps its plain text, as before
        return flip.count > 1 && flip.contains(key) && flip.contains(where: hasPicture) ? flip : items
    }
}

import Foundation

/// One card as exported from the web app (`tools/export_data.js`). Arrays are [English, German].
struct Card: Decodable {
    let n: [String?]   // name
    let d: [String?]   // card text (light HTML: <br>, <n>, <b> …)
    let x: [String?]?  // extra rules, shown folded (web `c.x`)
    let t: [String]    // types, English
    let k: String      // K kingdom, L landscape, X extra, P prize, A ally, B boon/hex
    let c: String?     // cost, e.g. "4", "7*", "3+"
    let p: Int?        // potion in the cost
    let dc: Int?       // debt in the cost
    let g: String?     // group (split pile, Heirloom, Prizes …), see CardData.groups

    var coins: Int { Int((c ?? "").prefix(while: \.isNumber)) ?? 0 }
    /// Same order as the web app: coins, then debt, then potion.
    var costKey: Int { coins * 100 + (dc ?? 0) * 10 + (p ?? 0) }
}

struct Box: Decodable, Identifiable {
    let id: String
    let n: [String?]
    let e: [String: [String]]   // edition ("1", "2") → card keys
}

/// A kingdom from the rulebooks (extra-recommended-sets), with its fixed extras.
struct RecommendedKingdom: Decodable {
    let n: String
    let s: [String]
    let l: [String]
    let bane: String?
    let ferry: String?
    let mouse: String?
    let river: String?
    let boons: [String]
    let colony: Bool
    let shelters: Bool

    private enum CodingKeys: String, CodingKey { case n, s, l, bane, ferry, mouse, river, boons, col, shel }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        n = try c.decode(String.self, forKey: .n)
        s = try c.decode([String].self, forKey: .s)
        l = try c.decode([String].self, forKey: .l)
        bane = try c.decodeIfPresent(String.self, forKey: .bane)
        ferry = try c.decodeIfPresent(String.self, forKey: .ferry)
        mouse = try c.decodeIfPresent(String.self, forKey: .mouse)
        river = try c.decodeIfPresent(String.self, forKey: .river)
        boons = try c.decodeIfPresent([String].self, forKey: .boons) ?? []
        colony = (try c.decodeIfPresent(Int.self, forKey: .col) ?? 0) != 0   // stored as 1
        shelters = (try c.decodeIfPresent(Int.self, forKey: .shel) ?? 0) != 0
    }
}

struct CardData: Decodable {
    let cards: [String: Card]
    let boxes: [Box]
    let types: [String: String]   // English type → German
    let official: [RecommendedKingdom]
    let groups: [String: [String]]   // group → member cards
    let expAlias: [String: [String]]   // box name in asset files → box ids (web `EXP_ALIAS`)

    static func load(from bundle: Bundle = .main) -> CardData {
        guard let url = bundle.url(forResource: "cards", withExtension: "json"),
              let json = try? Data(contentsOf: url),
              let data = try? JSONDecoder().decode(CardData.self, from: json)
        else { fatalError("cards.json missing or invalid – run node tools/export_data.js") }
        return data
    }

    /// All card keys of a box, every edition together.
    func cardKeys(inBox id: String) -> Set<String> {
        Set(boxes.first { $0.id == id }?.e.values.flatMap { $0 } ?? [])
    }

    /// The first box a card appears in.
    func boxID(of key: String) -> String? {
        boxes.first { box in box.e.values.contains { $0.contains(key) } }?.id
    }
}

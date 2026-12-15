import Foundation

/// One card as exported from the web app (`tools/export_data.js`). Arrays are [English, German].
struct Card: Decodable {
    let n: [String?]   // name
    let d: [String?]   // card text (light HTML: <br>, <n>, <b> …)
    let t: [String]    // types, English
    let k: String      // K kingdom, L landscape, X extra, P prize, A ally, B boon/hex
    let c: String?     // cost, e.g. "4", "7*", "3+"
    let p: Int?        // potion in the cost
    let dc: Int?       // debt in the cost

    var coins: Int { Int((c ?? "").prefix(while: \.isNumber)) ?? 0 }
    /// Same order as the web app: coins, then debt, then potion.
    var costKey: Int { coins * 100 + (dc ?? 0) * 10 + (p ?? 0) }
}

struct Box: Decodable, Identifiable {
    let id: String
    let n: [String?]
    let e: [String: [String]]   // edition ("1", "2") → card keys
}

struct RecommendedKingdom: Decodable {
    let n: String
    let s: [String]
    let l: [String]
}

struct CardData: Decodable {
    let cards: [String: Card]
    let boxes: [Box]
    let types: [String: String]   // English type → German
    let official: [RecommendedKingdom]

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

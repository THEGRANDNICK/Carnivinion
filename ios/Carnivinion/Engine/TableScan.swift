import Foundation

/// The table scan (web `liveScan` / `tsFinish`): card names read by the camera, in English or German, become a kingdom.
struct TableScan {
    private let names: [String: String]   // folded name → card key
    private let longest: [(name: String, key: String)]
    private let data: CardData

    init(data: CardData) {
        self.data = data
        var names: [String: String] = [:]
        for (key, card) in data.cards where ["K", "L", "A", "P"].contains(card.k) {
            for name in card.n.compactMap({ $0 }) + [key] { names[Self.fold(name)] = key }
        }
        self.names = names
        // names inside a longer line, longest first so "Grand Market" is not read as "Market"
        longest = names.filter { $0.key.count >= 6 }.map { (name: $0.key, key: $0.value) }.sorted { $0.name.count > $1.name.count }
    }

    /// Lower case, no accents, only letters and digits, single spaces.
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "ß", with: "ss")
            .map { $0.isLetter || $0.isNumber ? String($0) : " " }.joined()
            .split(separator: " ").joined(separator: " ")
    }

    /// The cards named in one recognized line: the whole line, or a long name inside it.
    func cards(in line: String) -> [String] {
        let folded = Self.fold(line)
        guard !folded.isEmpty else { return [] }
        if let key = names[folded] { return [key] }
        var rest = " \(folded) ", found: [String] = []
        for entry in longest where rest.contains(" \(entry.name) ") {
            found.append(entry.key)
            rest = rest.replacingOccurrences(of: " \(entry.name) ", with: "  ")
        }
        return found
    }

    /// Kingdom cards first, then by cost (web `TS.found.sort`).
    func sorted(_ keys: [String]) -> [String] {
        keys.sorted {
            let a = data.cards[$0], b = data.cards[$1]
            return ((a?.k == "K" ? 0 : 1), a?.costKey ?? 0, $0) < ((b?.k == "K" ? 0 : 1), b?.costKey ?? 0, $1)
        }
    }

    /// The kingdom of the found cards, or nil without a kingdom card (web `tsFinish`). A Bane among eleven cards with
    /// Young Witch is the cheapest-looking one of cost 2 or 3.
    func kingdom(_ found: [String]) -> Kingdom? {
        let kind = { (key: String) in data.cards[key]?.k }
        var supply = found.filter { kind($0) == "K" }
        guard !supply.isEmpty else { return nil }
        var bane: String?
        if supply.contains("Young Witch"), supply.count > 10 {
            bane = supply.last { $0 != "Young Witch" && ["2", "3"].contains(data.cards[$0]?.c ?? "") && data.cards[$0]?.p == nil
                && data.cards[$0]?.dc == nil }
            if let bane { supply.removeAll { $0 == bane } }
        }
        let landscapes = found.filter { kind($0) == "L" }
        var boxes: [String] = []
        for key in supply + landscapes { if let box = data.boxID(of: key), !boxes.contains(box) { boxes.append(box) } }
        var kingdom = Kingdom(boxes: boxes, supply: supply, landscapes: landscapes)
        kingdom.bane = bane
        kingdom.ally = found.first { kind($0) == "A" }
        kingdom.prophecy = found.first { kind($0) == "P" }
        return kingdom
    }
}

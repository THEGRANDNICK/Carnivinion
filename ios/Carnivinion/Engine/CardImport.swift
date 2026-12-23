import Foundation

/// An own card on its way into the app: new, or read from a file, with the picture that came along.
struct CardDraft {
    var card: CustomCard
    var picture: (@Sendable () -> Data?)?
}

/// Finished cards from a card generator (web `importCards`): a picture is named after its card, and the "Editable files"
/// of dominion-generator.pages.dev (`{"format":"dominion-card", "title", "types", "cost", "text", "art"}`) fill in the rest.
enum CardImport {
    typealias File = (name: String, read: @Sendable () -> Data?)

    private struct Editable: Decodable {
        struct Art: Decodable { let file: String? }
        /// Words, a number, or a text with its own size (`{"text": …}`).
        enum Text: Decodable {
            case plain(String)

            init(from decoder: Decoder) throws {
                struct Sized: Decodable { let text: String }
                let value = try? decoder.singleValueContainer()
                if let text = try? value?.decode(String.self) { self = .plain(text); return }
                if let number = try? value?.decode(Int.self) { self = .plain(String(number)); return }
                self = .plain((try? Sized(from: decoder))?.text ?? "")
            }

            var string: String { if case .plain(let text) = self { return text } else { return "" } }
        }
        let format: String
        let title: Text?
        let types: Text?
        let cost: Text?
        let text: [Text]?
        let art: Art?
    }

    /// `own`: a card with the same name is replaced, or only gets the new picture. `types`: English type → German.
    /// `points`: the language's short word for victory points.
    static func drafts(_ files: [File], own: [CustomCard], types: [String: String], points: String) -> [CardDraft] {
        let files = files.map { (name: String($0.name.split(separator: "/").last ?? ""), read: $0.read) }.filter { !$0.name.hasPrefix(".") }
        var drafts: [CardDraft] = []
        var art = Set<String>()   // the bare artwork, not the card
        for file in files where file.name.lowercased().hasSuffix(".json") {
            guard let data = file.read(), let json = try? JSONDecoder().decode(Editable.self, from: data),
                  json.format == "dominion-card" else { continue }
            var card = self.card(json, types: types, points: points)
            if let old = known(card.n, in: own) { (card.id, card.b) = (old.id, old.b) }
            drafts.append(CardDraft(card: card))
            if let name = json.art?.file { art.insert(name) }
        }
        for file in files where !art.contains(file.name) {
            let parts = file.name.split(separator: ".")
            guard parts.count > 1, ["png", "jpg", "jpeg", "webp", "gif", "heic"].contains(parts.last?.lowercased() ?? ""),
                  parts.dropLast().last != "icon" else { continue }
            let name = parts.dropLast().joined(separator: ".").replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespaces)
            if let index = drafts.firstIndex(where: { $0.picture == nil && AssetNames.plain($0.card.n) == AssetNames.plain(name) }) {
                drafts[index].picture = file.read
            } else {
                let card = known(name, in: own) ?? CustomCard(id: "", n: String(name.prefix(40)), c: "3", t: ["Action"], d: "")
                drafts.append(CardDraft(card: card, picture: file.read))
            }
        }
        return drafts
    }

    private static func known(_ name: String, in own: [CustomCard]) -> CustomCard? {
        let plain = AssetNames.plain(name)
        return plain.isEmpty ? nil : own.first { AssetNames.plain($0.n) == plain }
    }

    private static func card(_ json: Editable, types: [String: String], points: String) -> CustomCard {
        let names = (json.types?.string ?? "").replacingOccurrences(of: " – ", with: " - ").components(separatedBy: " - ")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            .map { name in types[name] != nil ? name : types.first { $0.value == name }?.key ?? name }
        let cost = (json.cost?.string ?? "").drop { !$0.isNumber }.prefix(while: \.isNumber)
        let text = (json.text ?? []).map { line($0.string, points: points) }.joined(separator: "\n")
        return CustomCard(id: "", n: String((json.title?.string ?? "").trimmingCharacters(in: .whitespaces).prefix(40)),
                          c: cost.isEmpty ? "0" : String(cost), t: names.isEmpty ? ["Action"] : names,
                          d: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The generator's marks as words: "+{coin:2}" → "+2 Coin", "**bold**" → "bold", "---" (a dividing line) → an empty line.
    private static func line(_ text: String, points: String) -> String {
        if text == "---" { return "" }
        var text = text.replacingOccurrences(of: "^> ?|\\*+", with: "", options: .regularExpression)
            .replacingOccurrences(of: "{br}", with: "\n")
        for (mark, word) in [("coin", "Coin"), ("vp", points), ("debt", "Debt"), ("potion", "Potion"), ("sun", "Sun"), ("book", "📖")] {
            text = text.replacingOccurrences(of: "\\{\(mark):([^}]*)\\}", with: "$1 \(word)", options: .regularExpression)
                .replacingOccurrences(of: "{\(mark)}", with: word)
        }
        return text
    }
}

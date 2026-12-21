import Foundation

/// What the "Card" home-screen widget can show: the kingdom cards of the owned expansions, in the app's language.
/// The app writes it into the shared app group when the collection or the language changes; the widget only reads it.
struct CardWidgetDeck: Codable, Equatable {
    struct Card: Codable, Equatable {
        var key: String
        var name: String
        /// English and German name, both searched in the widget's edit sheet.
        var names: [String]
        var cost: String
        var potion: Int
        var debt: Int
        /// "Aktion – Angriff", in the app's language.
        var types: String
        var box: String
        var text: String
    }

    /// How often a random card changes.
    enum Pace: String, Codable, CaseIterable {
        case hourly, threeHours, daily

        var seconds: TimeInterval { switch self { case .hourly: 3600; case .threeHours: 3 * 3600; case .daily: 86400 } }
    }

    /// An expansion the widget's edit sheet offers to draw from.
    struct Box: Codable, Equatable {
        var id: String
        var name: String
    }

    var cards: [Card] = []
    /// The expansions that have cards in the deck, in the app's order; nil in a deck written by an older app.
    var boxes: [Box]?

    static let file = "card-widget.json"

    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: PodiumSnapshot.group)?.appendingPathComponent(file)
    }

    static func read() -> CardWidgetDeck? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CardWidgetDeck.self, from: data)
    }

    func card(_ key: String) -> Card? { cards.first { $0.key == key } }

    /// The deck of only these expansions' cards; the whole deck when none is chosen or none of them has cards.
    func only(boxes ids: [String]) -> CardWidgetDeck {
        let wanted = Set(ids)
        let kept = cards.filter { wanted.contains($0.box) }
        return kept.isEmpty ? self : CardWidgetDeck(cards: kept, boxes: boxes?.filter { wanted.contains($0.id) })
    }

    /// The player's own card pictures, small, for the widget (#36): one file a card, named by its key.
    static var pictures: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: PodiumSnapshot.group)?
            .appendingPathComponent("widget-pictures", isDirectory: true)
    }

    static func pictureFile(_ key: String, in folder: URL) -> URL {
        folder.appendingPathComponent((key.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? key) + ".jpg")
    }

    /// A box's emblem drawn from the player's own pictures, for the widget; none means the exported emblem.
    static func emblemFile(_ box: String, in folder: URL) -> URL {
        pictureFile("emblem:" + box, in: folder)
    }

    /// The cards whose German or English name contains the text, ignoring case, accents and curly apostrophes
    /// (the phone's keyboard types ’ in "Witch’s"); all for an empty text.
    func search(_ text: String) -> [Card] {
        let wanted = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\u{2019}", with: "'")
        guard !wanted.isEmpty else { return cards }
        return cards.filter { card in
            card.names.contains {
                $0.replacingOccurrences(of: "\u{2019}", with: "'").range(of: wanted, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    /// The step a date falls in, counted from 1970 in the phone's time zone, so a daily card changes at midnight.
    static func step(at date: Date, pace: Pace, calendar: Calendar = .current) -> Int {
        let local = date.timeIntervalSince1970 + TimeInterval(calendar.timeZone.secondsFromGMT(for: date))
        return Int((local / pace.seconds).rounded(.down))
    }

    /// When the step after the date's one starts.
    static func nextChange(after date: Date, pace: Pace, calendar: Calendar = .current) -> Date {
        let offset = TimeInterval(calendar.timeZone.secondsFromGMT(for: date))
        return Date(timeIntervalSince1970: TimeInterval(step(at: date, pace: pace, calendar: calendar) + 1) * pace.seconds - offset)
    }

    /// The random card of a step: every round through the deck is its own shuffle, so no card comes back
    /// before all were shown, and the same step always gives the same card.
    func random(step: Int) -> Card? {
        guard !cards.isEmpty else { return nil }
        let count = cards.count
        let round = Int((Double(step) / Double(count)).rounded(.down))
        var generator = SeededGenerator(seed: UInt64(bitPattern: Int64(round)))
        let order = cards.indices.shuffled(using: &generator)
        return cards[order[((step % count) + count) % count]]
    }
}

/// A small, stable random generator (SplitMix64): the system one differs per run.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

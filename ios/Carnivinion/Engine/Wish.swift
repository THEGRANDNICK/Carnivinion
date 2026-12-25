import Foundation

/// The words and card labels behind "Describe a game" (web `WISH`).
struct WishData: Decodable {
    let words: [String: String]   // label → the words for it, as a pattern
    let much: [String: String]    // few, none, many, some → the words for it
    let after: String
    let free: String
    let common: String
    let number: String
    let types: [String: String]
    let cards: [String: [String]]
    let base: [String: Int]
    let pairs: [[String]]
}

/// A wish read from the players' own words (web `readWish`).
struct Wish: Equatable {
    enum Much: String { case some, few, many, none }

    /// Label → how much of it.
    var want: [String: Much] = [:]
    /// The labels in the order they were said.
    var order: [String] = []
    var cards: [String] = []
    /// Named cards nobody owns: what they do counts as the wish.
    var missing: [String] = []
    var not: [String] = []
    var boxes: [String] = []
    /// Boxes that stay out.
    var out: [String] = []
    var count: Int?

    var isEmpty: Bool { want.isEmpty && cards.isEmpty && not.isEmpty && boxes.isEmpty && out.isEmpty }

    mutating func put(_ label: String, _ much: Much) {
        let rank: [Much: Int] = [.some: 1, .few: 2, .many: 3, .none: 4]
        if want[label] == nil { order.append(label) }
        if rank[much, default: 0] > want[label].flatMap({ rank[$0] }) ?? 0 { want[label] = much }
    }

    mutating func drop(_ label: String) {
        want[label] = nil
        order.removeAll { $0 == label }
    }
}

/// The boxes and ten cards found for a wish, with what each card does.
struct WishResult: Equatable {
    var boxes: [String]
    var cards: [String]
    var score: Double
    var labels: [String: Set<String>]
    /// What the extra piles (a Bane, the Ferryman's card) must not be.
    var avoid: [String]
}

/// Two cards of a kingdom that make each other better; `key` is the reason's string.
struct WishPair: Equatable, Identifiable {
    let key: String, a: String, b: String
    var id: String { key }
}

// MARK: reading

/// Reads the text: boxes and card names first (typos allowed in long names), then the words around them.
private struct WishReader {
    let data: CardData
    var text: String
    var found: [Word] = []
    var wish = Wish()

    init(data: CardData, text: String) {
        self.data = data
        self.text = " " + Self.fold(text).replacingOccurrences(of: "§", with: " ") + " "
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
            .replacingOccurrences(of: "ß", with: "ss").replacingOccurrences(of: "[’‘]", with: "'", options: .regularExpression)
    }
    static func bare(_ text: String) -> String { fold(text).filter { $0.isASCII && ($0.isLetter || $0.isNumber) } }

    static func matches(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        let regex = try? NSRegularExpression(pattern: pattern)
        return regex?.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length)) ?? []
    }

    mutating func readCount() {
        guard let hit = Self.matches(data.wish.number, in: text).first else { return }
        let word = (text as NSString).substring(with: hit.range(at: 1))
        let words = ["two": 2, "zwei": 2, "three": 3, "drei": 3, "four": 4, "vier": 4, "five": 5, "funf": 5]
        wish.count = max(1, Int(word) ?? words[word] ?? 1)
    }

    mutating func readBoxes() {
        for box in data.boxes where box.id != "dominion" && !CardData.isExtraBox(box.id) {
            for name in box.n.compactMap({ $0 }) {
                let pattern = "(?<![a-z0-9])" + NSRegularExpression.escapedPattern(for: Self.fold(name)) + "(?![a-z0-9])"
                guard let hit = Self.matches(pattern, in: text).first else { continue }
                found.append(.box(box.id))
                text = (text as NSString).replacingCharacters(in: hit.range, with: "§\(found.count - 1)§")
            }
        }
    }

    /// Longest names first; each one found becomes §<number>§ in the text.
    mutating func readCards() {
        var names: [String: String] = [:]
        for key in data.cards.keys.sorted() where data.cards[key]?.k == "K" {
            for name in data.cards[key]?.n ?? [] { if let name { names[Self.bare(name)] = key } }
        }
        let words = data.wish.words.values.joined(separator: "|")
        for length in stride(from: 4, through: 1, by: -1) {
            let pattern = "(?<![a-z0-9§])(?=([a-z0-9]+(?:[ '-]+[a-z0-9]+){\(length - 1)})(?![a-z0-9§]))"
            var free = Int.max   // from the back, so the ranges in front stay right
            for hit in Self.matches(pattern, in: text).reversed() where hit.range(at: 1).upperBound <= free {
                let name = Self.bare((text as NSString).substring(with: hit.range(at: 1)))
                guard Self.matches("^(\(data.wish.common))$", in: name).isEmpty else { continue }
                let typo = length <= 2 && name.count >= 7 && Self.matches(words, in: name).isEmpty
                guard let key = names[name] ?? (typo ? near(name, names) : nil) else { continue }
                found.append(.card(key))
                text = (text as NSString).replacingCharacters(in: hit.range(at: 1), with: "§\(found.count - 1)§")
                free = hit.range(at: 1).location
            }
        }
    }

    private func near(_ name: String, _ names: [String: String]) -> String? {
        let close = names.keys.filter { abs($0.count - name.count) <= 2 && $0.first == name.first }
            .map { (Self.distance(Array($0), Array(name)), $0) }.min { $0 < $1 }
        return close.flatMap { $0.0 <= (name.count < 9 ? 1 : 2) ? names[$0.1] : nil }
    }

    /// How many letters differ (web `lev`).
    private static func distance(_ a: [Character], _ b: [Character]) -> Int {
        var last = Array(0...b.count)
        for (i, x) in a.enumerated() {
            var row = [i + 1]
            for (j, y) in b.enumerated() { row.append(min(last[j + 1] + 1, row[j] + 1, last[j] + (x == y ? 0 : 1))) }
            last = row
        }
        return last[b.count]
    }

    enum Word { case much(Wish.Much), and, label(String), card(String), box(String) }
    private struct Event { let range: NSRange, word: Word }

    /// What is said about a thing holds up to the next comma or "but"; "and" carries it on.
    mutating func readWords() {
        let marked = Self.matches("[.,;:!?()\\n]|\\b(?:but|aber|sondern)\\b", in: text)
        var start = 0
        for end in marked.map(\.range) + [NSRange(location: (text as NSString).length, length: 0)] {
            readPart((text as NSString).substring(with: NSRange(location: start, length: end.location - start)))
            start = end.upperBound
        }
        if let peace = wish.want["peace"] {
            wish.drop("peace")
            if peace != .none {
                wish.drop("attack")
                wish.put("attack", .none)
            }
        }
    }

    private func events(_ part: String) -> [Event] {
        var events: [Event] = []
        for (much, pattern) in data.wish.much {
            guard let much = Wish.Much(rawValue: much) else { continue }
            events += Self.matches(pattern, in: part).map { Event(range: $0.range, word: .much(much)) }
        }
        for (label, pattern) in data.wish.words {
            events += Self.matches(pattern, in: part).map { Event(range: $0.range, word: .label(label)) }
        }
        events += Self.matches("\\b(and|und|or|oder)\\b", in: part).map { Event(range: $0.range, word: .and) }
        for hit in Self.matches("§(\\d+)§", in: part) {
            guard let index = Int((part as NSString).substring(with: hit.range(at: 1))) else { continue }
            events.append(Event(range: hit.range, word: found[index]))
        }
        return events.sorted { ($0.range.location, -$0.range.length) < ($1.range.location, -$1.range.length) }
    }

    private mutating func readPart(_ part: String) {
        let after = !Self.matches(data.wish.after, in: part).isEmpty   // "Angriffe mag ich nicht"
        var much = Wish.Much.some, end = 0, open = false   // open: a "not" still waits for its thing
        for event in events(part) {
            switch event.word {
            case .and:
                if open { much = .some }
                open = false
            case .much(let next):
                guard event.range.location >= end else { continue }
                end = event.range.upperBound
                much = open ? Self.negated(next) : next
                open = much == .none
            case .label, .card, .box:
                let rest = (part as NSString).substring(from: event.range.upperBound)
                if after {
                    take(event.word, much == .many ? .few : .none)
                } else {
                    take(event.word, Self.matches(data.wish.free, in: rest).isEmpty ? much : .none)   // "angriffsfrei"
                }
                open = false
            }
        }
    }

    /// "nicht viele" is few, "don't like" stays a not.
    private static func negated(_ next: Wish.Much) -> Wish.Much {
        switch next {
        case .many, .few: return .few
        case .some, .none: return .none
        }
    }

    private mutating func take(_ word: Word, _ much: Wish.Much) {
        func add(_ item: String, to list: inout [String]) { if !list.contains(item) { list.append(item) } }
        switch word {
        case .label(let label): wish.put(label, much)
        case .card(let key): if much == .none { add(key, to: &wish.not) } else { add(key, to: &wish.cards) }
        case .box(let id): if much == .none { add(id, to: &wish.out) } else { add(id, to: &wish.boxes) }
        case .much, .and: break
        }
    }
}

// MARK: finding

extension Randomizer {

    func readWish(_ text: String) -> Wish {
        var reader = WishReader(data: data, text: text)
        reader.readCount()
        reader.readBoxes()
        reader.readCards()
        reader.readWords()
        var wish = reader.wish
        let boxes = ownedBoxes(), own = Set(boxes.flatMap(boxCards)).subtracting(settings.blocked)
        wish.cards.removeAll { wish.not.contains($0) }
        wish.boxes.removeAll { wish.out.contains($0) || !boxes.contains($0) }
        wish.out.removeAll { !boxes.contains($0) }
        wish.missing = wish.cards.filter { !own.contains($0) }
        wish.cards.removeAll { !own.contains($0) }
        // a card nobody owns, or a blocked one, stands for what it does: "like Masquerade" is a wish for interaction
        for label in wish.missing.flatMap({ wishLabels($0).sorted() })
        where data.wish.words[label] != nil && wish.want[label] == nil && !["easy", "hard"].contains(label) { wish.put(label, .some) }
        return wish
    }

    /// What a kingdom card does: from its types, its text and the hand-checked lists (web `wishLabels`).
    func wishLabels(_ key: String) -> Set<String> {
        let text = data.cards[key]?.d.first.flatMap { $0 } ?? ""
        var labels = Set(data.wish.types.filter { has(key, $0.value) }.keys)
        labels.formUnion(["village", "draw", "trash", "buy"].filter { meets($0, key) })
        if text.range(of: #"\+[2-9] Coin"#, options: .regularExpression) != nil { labels.insert("money") }
        labels.formUnion(data.wish.cards.filter { $0.value.contains(key) }.keys)
        let length = text.replacingOccurrences(of: "<[^>]*>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).utf16.count
        if length >= 220 { labels.insert("hard") }
        if length <= 90, labels.isDisjoint(with: ["combo", "duration", "night"]) { labels.insert("easy") }
        return labels
    }

    /// How well a set of cards fits: what was asked for, a playable base, good pairs, a spread of costs (web `wishScore`).
    func wishScore(_ cards: [String], _ wish: Wish, labels: [String: Set<String>], boxes: [String]) -> Double {
        var count: [String: Double] = [:]
        for card in cards { for label in labels[card] ?? [] { count[label, default: 0] += 1 } }
        var sum = -4 * Double(cards.filter { labels[$0]?.isSubset(of: ["easy", "hard"]) ?? true }.count)   // every card has a reason
        for (label, much) in wish.want where label != "balance" { sum += points(much, count[label] ?? 0) }
        for (label, need) in data.wish.base {
            let n = count[label] ?? 0
            if wish.want[label] == nil { sum += (wish.want["balance"] == nil ? 5 : 8) * min(n, Double(need)) / Double(need) }
            if n == 0, settings.rules.contains(label) { sum -= 20 }
        }
        if settings.reactionWithAttack, count["attack"] != nil, !cards.contains(where: { has($0, "Reaction") }) { sum -= 20 }
        for pair in data.wish.pairs where count[pair[0]] != nil && count[pair[1]] != nil { sum += 3 }
        return sum + spread(cards) - 6 * Double(boxes.filter { box in !cards.contains { data.boxID(of: $0) == box } }.count)
    }

    /// What `n` cards of a wished kind are worth.
    private func points(_ much: Wish.Much, _ n: Double) -> Double {
        switch much {
        case .many: return 20 * min(n, 5) / 5
        case .some: return 12 * min(n, 3) / 3 - 2 * max(0, n - 5)
        case .few: return n > 0 ? 6 - 6 * (n - 1) : 0
        case .none: return 0
        }
    }

    private func spread(_ keys: [String]) -> Double {
        let cards = keys.compactMap { data.cards[$0] }
        var costs: [Int: Int] = [:]
        for card in cards { costs[card.costKey, default: 0] += 1 }
        let mixed = cards.contains { $0.coins <= 3 && $0.dc == nil } && cards.contains { $0.coins >= 5 || $0.dc != nil }
        return (mixed ? 0 : -5) - 2 * Double(max(0, (costs.values.max() ?? 0) - 4))
    }

    /// The boxes and the ten cards that fit a wish best, of a few tries: `count` boxes (nil: up to three), `prefer` among them.
    mutating func find(_ wish: Wish, count: Int?, prefer: [String]) -> WishResult? {
        let own = ownedBoxes().filter { !wish.out.contains($0) }
        let named = Array(wish.cards.filter { !settings.blocked.contains($0) && !wish.not.contains($0) }.prefix(10))
        var must: [String] = []
        for box in prefer + named.compactMap({ card in own.first { boxCards($0).contains(card) } })
        where own.contains(box) && !must.contains(box) { must.append(box) }
        let size = count ?? (prefer.isEmpty ? max(3, must.count) : must.count)
        let (cards, labels) = wishPool(wish, named: named, boxes: own)
        let all = own.flatMap(boxCards).filter { isKingdom($0) && !settings.blocked.contains($0) }
        let avoid = Array(Set(all + wish.not + wish.out.flatMap(boxCards)).subtracting(cards.values.joined()))
        var best: WishResult?
        for _ in 0..<8 {
            var boxes = must
            for box in own.filter({ !must.contains($0) }).shuffled(using: &rng) {
                if boxes.count >= size, Set(boxes.flatMap { cards[$0] ?? [] }).count >= 10 { break }
                boxes.append(box)
            }
            let pool = Array(Set(boxes.flatMap { cards[$0] ?? [] })).sorted()
            guard pool.count >= 10 else { return nil }
            var set = Array((named + preferUnseen(pool.filter { !named.contains($0) })).prefix(10))
            var score = wishScore(set, wish, labels: labels, boxes: boxes)
            for _ in 0..<(named.count < 10 ? 700 : 0) {
                let card = pool[Int.random(in: 0..<pool.count, using: &rng)]
                if set.contains(card) { continue }
                var next = set
                next[Int.random(in: named.count..<10, using: &rng)] = card
                let better = wishScore(next, wish, labels: labels, boxes: boxes)
                if better > score { (set, score) = (next, better) }
            }
            if score > best?.score ?? -.infinity {
                best = WishResult(boxes: boxes, cards: set, score: score, labels: labels, avoid: avoid)
            }
        }
        return best
    }

    /// Each box's cards that may be used for the wish, and what every one of them does.
    private func wishPool(_ wish: Wish, named: [String], boxes: [String]) -> ([String: [String]], [String: Set<String>]) {
        let blocked = Set(settings.blocked + wish.not)
        var none = Set(wish.want.filter { $0.value == .none }.keys)
        if settings.noAttacks, wish.want["attack"] == nil { none.insert("attack") }
        var labels: [String: Set<String>] = [:], cards: [String: [String]] = [:]
        for box in boxes {
            cards[box] = boxCards(box).filter { key in
                guard isKingdom(key) else { return false }
                let does = labels[key] ?? wishLabels(key)
                labels[key] = does
                return named.contains(key) || !blocked.contains(key) && does.isDisjoint(with: none)
            }
        }
        return (cards, labels)
    }

    /// Why these cards: the good pairs, with one card for each side (web `wishPairs`).
    func wishPairs(_ found: WishResult) -> [WishPair] {
        var used = Set<String>()
        func one(_ label: String, not other: String? = nil) -> String? {
            let fitting = found.cards.filter { $0 != other && found.labels[$0]?.contains(label) == true }
            let card = fitting.first { !used.contains($0) } ?? fitting.first
            if let card { used.insert(card) }
            return card
        }
        return data.wish.pairs.compactMap { pair in
            guard let a = one(pair[0]), let b = one(pair[1], not: a) else { return nil }
            return WishPair(key: "wp_\(pair[0])_\(pair[1])", a: a, b: b)
        }
    }
}

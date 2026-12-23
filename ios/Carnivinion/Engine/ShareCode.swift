import Foundation

/// The website's kingdom codes, so a link or QR code works in both directions:
/// `#c=` the compact binary code (web `encodeC` / `decodeC`) and `#q=` the older text code (web `decodeQ`).
/// Cards are numbered by their key in sorted order, boxes and modes by their place in the data.
struct ShareCode {
    let index: [String]
    let position: [String: Int]
    let boxes: [String]

    /// `added`: a card's `q`, so cards added later come after the older ones and codes already shared keep their cards.
    init(cards: some Collection<String>, boxes: [String], added: (String) -> Int = { _ in 0 }) {
        index = cards.sorted { (added($0), $0) < (added($1), $1) }
        position = Dictionary(uniqueKeysWithValues: index.enumerated().map { ($1, $0) })
        self.boxes = boxes
    }

    /// Without the own cards and boxes: they exist on one device only and would shift the numbers of the others.
    init(data: CardData) {
        self.init(cards: data.cards.keys.filter { !$0.hasPrefix("custom:") },
                  boxes: data.boxes.map(\.id).filter { !CardData.isOwnBox($0) }) { data.cards[$0]?.q ?? 0 }
    }

    private static let bits = 11

    // MARK: #c=

    func encode(_ kingdom: Kingdom) -> String {
        var w = BitWriter()
        let known = { (list: [String]) in list.filter { position[$0] != nil } }
        w.write(4, 3)
        var mask = 0
        for box in kingdom.boxes { if let i = boxes.firstIndex(of: box), i < 24 { mask |= 1 << i } }
        w.write(mask, 24)
        let supply = known(kingdom.supply).prefix(15), lands = known(kingdom.landscapes).prefix(7)
        w.write(supply.count, 4)
        supply.forEach { w.write(position[$0]!, Self.bits) }
        w.write(lands.count, 3)
        lands.forEach { w.write(position[$0]!, Self.bits) }
        for card in kingdom.singles {
            if let card, let i = position[card] {
                w.write(1, 1)
                w.write(i, Self.bits)
            } else {
                w.write(0, 1)
            }
        }
        let boons = known(kingdom.boons).prefix(3)
        w.write(boons.count, 2)
        boons.forEach { w.write(position[$0]!, Self.bits) }
        let traits = kingdom.traits.sorted { $0.key < $1.key }.filter { position[$0.key] != nil && position[$0.value] != nil }.prefix(3)
        w.write(traits.count, 2)
        traits.forEach { w.write(position[$0.key]!, Self.bits); w.write(position[$0.value]!, Self.bits) }
        w.write(kingdom.flags, 4)
        w.write(kingdom.mode.flatMap { GameMode.ids.firstIndex(of: $0) }.map { $0 + 1 } ?? 0, 5)
        w.write(max(0, min(7, kingdom.players - 1)), 3)
        return Self.base64URL(w.bytes)
    }

    func decode(_ code: String) -> Kingdom? {
        guard let bytes = Self.unbase64URL(code) else { return nil }
        var r = BitReader(bytes: bytes)
        let card = { (r: inout BitReader) -> String? in
            let i = try r.read(Self.bits)
            return i < index.count ? index[i] : nil
        }
        do {
            guard try r.read(3) == 4 else { return nil }
            let mask = try r.read(24)
            var kingdom = Kingdom(boxes: boxes.enumerated().filter { $0.offset < 24 && mask & (1 << $0.offset) != 0 }.map(\.element),
                                  supply: [], landscapes: [])
            let cards = { (r: inout BitReader, bits: Int) -> [String] in try (0..<(r.read(bits))).compactMap { _ in try card(&r) } }
            kingdom.supply = try cards(&r, 4)
            kingdom.landscapes = try cards(&r, 3)
            kingdom.singles = try (0..<8).map { _ in try r.read(1) == 1 ? card(&r) : nil }
            kingdom.boons = try cards(&r, 2)
            for _ in 0..<(try r.read(2)) {
                let trait = try card(&r), pile = try card(&r)
                if let trait, let pile { kingdom.traits[trait] = pile }
            }
            kingdom.flags = try r.read(4)
            let mode = try r.read(5)
            if mode > 0, mode <= GameMode.ids.count { kingdom.mode = GameMode.ids[mode - 1] }
            if let players = try? r.read(3) + 1, (2...6).contains(players) { kingdom.players = players }
            return kingdom.supply.isEmpty ? nil : kingdom
        } catch {
            return nil
        }
    }

    // MARK: #q=

    func decodeText(_ code: String) -> Kingdom? {
        let parts = code.components(separatedBy: ".")
        guard parts.first == "3", parts.count >= 4 else { return nil }
        let part = { (i: Int) in i < parts.count ? parts[i] : "" }
        let card = { (x: Substring) -> String? in Int(x, radix: 36).flatMap { index.indices.contains($0) ? index[$0] : nil } }
        let list = { (x: String) in x.split(separator: "-").compactMap(card) }
        let boxIDs = part(1).split(separator: "-").compactMap { Int($0, radix: 36) }
            .compactMap { boxes.indices.contains($0) ? boxes[$0] : nil }
        var kingdom = Kingdom(boxes: boxIDs, supply: list(part(2)), landscapes: list(part(3)))
        kingdom.singles = (0..<8).map { i in
            let fields = part(4).components(separatedBy: "-")
            return i < fields.count ? card(Substring(fields[i])) : nil
        }
        kingdom.boons = list(part(5))
        for pair in part(6).split(separator: "-") {
            let two = pair.split(separator: "_")
            if two.count == 2, let trait = card(two[0]), let pile = card(two[1]) { kingdom.traits[trait] = pile }
        }
        kingdom.flags = Int(part(7), radix: 36) ?? 0
        if let mode = Int(part(8), radix: 36), GameMode.ids.indices.contains(mode) { kingdom.mode = GameMode.ids[mode] }
        return kingdom.supply.isEmpty ? nil : kingdom
    }

    /// A kingdom from a scanned or pasted text: a website link with `#c=` or `#q=`, or the bare code.
    func kingdom(from text: String) -> Kingdom? {
        if let c = Self.value(of: "c", in: text) { return decode(c) }
        if let q = Self.value(of: "q", in: text) { return decodeText(q.removingPercentEncoding ?? q) }
        return text.contains("#") ? nil : decode(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The value of `#key=` or `&key=` in a link.
    static func value(of key: String, in text: String) -> String? {
        guard let range = text.range(of: "[#&]\(key)=([^&\\s]+)", options: .regularExpression) else { return nil }
        return String(text[range].dropFirst(key.count + 2))
    }

    // MARK: base64url

    static func base64URL(_ bytes: [UInt8]) -> String {
        Data(bytes).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func unbase64URL(_ text: String) -> [UInt8]? {
        var s = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        s += String(repeating: "=", count: (4 - s.count % 4) % 4)
        return Data(base64Encoded: s).map { [UInt8]($0) }
    }
}

private extension Kingdom {
    /// The single cards in the web's order `bane, army, ferry, mouse, river, ally, proph, obel`.
    var singles: [String?] {
        get { [bane, army, ferry, mouse, river, ally, prophecy, obelisk] }
        set { (bane, army, ferry, mouse, river, ally, prophecy, obelisk) = (newValue[0], newValue[1], newValue[2], newValue[3],
                                                                             newValue[4], newValue[5], newValue[6], newValue[7]) }
    }

    /// Colony 1, Shelters 2, start with Curses 4, with an extra Silver 8.
    var flags: Int {
        get { (colony ? 1 : 0) | (shelters ? 2 : 0) | (start == "curse" ? 4 : 0) | (start == "silver" ? 8 : 0) }
        set {
            colony = newValue & 1 != 0
            shelters = newValue & 2 != 0
            start = newValue & 8 != 0 ? "silver" : newValue & 4 != 0 ? "curse" : nil
        }
    }
}

private struct BitWriter {
    private(set) var full: [UInt8] = []
    private var current = 0, filled = 0

    mutating func write(_ value: Int, _ bits: Int) {
        for i in stride(from: bits - 1, through: 0, by: -1) {
            current = (current << 1) | ((value >> i) & 1)
            filled += 1
            if filled == 8 {
                full.append(UInt8(current))
                current = 0
                filled = 0
            }
        }
    }

    var bytes: [UInt8] { filled == 0 ? full : full + [UInt8(current << (8 - filled))] }
}

private struct BitReader {
    struct End: Error {}
    let bytes: [UInt8]
    private var position = 0

    init(bytes: [UInt8]) { self.bytes = bytes }

    mutating func read(_ bits: Int) throws -> Int {
        var value = 0
        for _ in 0..<bits {
            guard position >> 3 < bytes.count else { throw End() }
            value = (value << 1) | Int((bytes[position >> 3] >> (7 - UInt8(position & 7))) & 1)
            position += 1
        }
        return value
    }
}

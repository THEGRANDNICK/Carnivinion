import Foundation

/// What an imported file is, by its name, like the web app's `classify`: card pictures named after the card
/// ("Village.jpg", "Dorf.jpg"), and from the Dominion asset bundle `rule_<box>.pdf`, `cover_<box>.jpg`,
/// `icon_<box>.png` and `setup_<piece>.jpg`. Stored under the web's keys: the card key, `rule:<box>:<edition>`,
/// `cover:<box>:<edition>`, `icon:<box>:<edition>` (`c<edition>` for a combined icon) and `setup:<piece>`.
struct AssetNames {
    enum Kind: Equatable { case card, rule, cover, icon, setup }

    enum Match: Equatable {
        case asset(Kind, keys: [String])
        /// Not taken over; the reason is a string key (rType, rCard, rExp, rSetup).
        case skip(String)
    }

    private let data: CardData
    private let english: [String: String]
    private let names: [String: String]

    init(data: CardData) {
        self.data = data
        var english: [String: String] = [:], names: [String: String] = [:]
        func add(_ name: String?, _ key: String, to index: inout [String: String], normalize: (String) -> String) {
            guard let name else { return }
            let normal = normalize(name)
            if !normal.isEmpty && index[normal] == nil { index[normal] = key }
        }
        let keys = data.cards.keys.sorted()
        // English first: the asset bundle names cards in English ("Sauna-Avanto.jpg", "King's Court.jpg")
        for key in keys { add(key, key, to: &english, normalize: Self.plain); add(data.cards[key]?.n.first ?? nil, key, to: &english, normalize: Self.plain) }
        // the cards of a pile without card data of their own ("Dame Anna.jpg" → "Knights#Dame Anna", web `VIRT`)
        for pile in CardData.describedPiles.union(CardData.virtualPiles.keys).sorted() {   // and "Amphora.jpg" → "Loot#Amphora" (#83)
            for member in data.pileMembers(pile) {
                add(member.components(separatedBy: "#").last, member, to: &english, normalize: Self.plain)
                add(data.subCard(member, language: 1)?.name, member, to: &names, normalize: Self.german)   // "Amphore.jpg"
            }
        }
        for key in keys {
            for name in [key, data.cards[key]?.n.first ?? nil].compactMap({ $0 }) {
                for part in name.components(separatedBy: " / ") + name.components(separatedBy: " - ") {
                    add(part, key, to: &english, normalize: Self.plain)
                }
            }
        }
        // then any language, with German umlauts written out too ("Dorf.jpg", "Koenigshof.jpg")
        for key in keys {
            for name in [key] + (data.cards[key]?.n ?? []).compactMap({ $0 }) {
                add(name, key, to: &names, normalize: Self.german)
                add(name, key, to: &names, normalize: Self.plain)
                if name.contains("/") {
                    for part in name.split(separator: "/") {
                        add(part.trimmingCharacters(in: .whitespaces), key, to: &names, normalize: Self.german)
                        add(part.trimmingCharacters(in: .whitespaces), key, to: &names, normalize: Self.plain)
                    }
                }
            }
        }
        self.english = english
        self.names = names
    }

    /// Web `norm2`: lower case, accents dropped, ß as ss, only letters and digits.
    static func plain(_ text: String) -> String {
        let folded = text.lowercased().folding(options: .diacriticInsensitive, locale: nil).replacingOccurrences(of: "ß", with: "ss")
        return String(folded.unicodeScalars.filter { ("a"..."z").contains($0) || ("0"..."9").contains($0) }.map(Character.init))
    }

    /// Web `norm`: like `plain`, but ä, ö, ü written as ae, oe, ue first.
    static func german(_ text: String) -> String {
        var lower = text.lowercased()
        for (umlaut, written) in [("ä", "ae"), ("ö", "oe"), ("ü", "ue")] { lower = lower.replacingOccurrences(of: umlaut, with: written) }
        return plain(lower)
    }

    /// "seaside_2nd_edition_update_pack" → (["seaside"], "u"); no suffix means the first edition.
    func expansion(_ name: String) -> (boxes: [String], edition: String)? {
        var id = name.lowercased().replacingOccurrences(of: "&", with: "and")
            .replacingOccurrences(of: "[\\s-]+", with: "_", options: .regularExpression)
        var edition = "1"
        for (suffix, value) in [("_2nd_edition_update_pack", "u"), ("_update_pack", "u"), ("_2nd_edition", "2"), ("_1st_edition", "1")]
        where id.hasSuffix(suffix) {
            id.removeLast(suffix.count)
            edition = value
            break
        }
        guard let boxes = data.expAlias[id] else { return nil }
        return (boxes, edition)
    }

    /// Zip entries that are no asset (web import): system files give their reason, the web's own backup files go quietly ("").
    static func systemReason(_ path: String) -> String? {
        let base = String(path.split(separator: "/").last ?? "")
        if ["carnivinion-custom.json", "carnivinion-games.json"].contains(base) { return "" }
        if path.contains("__MACOSX") || base.hasPrefix(".") || ["thumbs.db", "desktop.ini"].contains(base.lowercased()) { return "rSystem" }
        return nil
    }

    func classify(_ path: String) -> Match {
        let base = String(path.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last ?? "")
        let ext = (base.range(of: ".", options: .backwards).map { String(base[$0.upperBound...]) } ?? "").lowercased()
        let stem = base.range(of: ".", options: .backwards).map { String(base[..<$0.lowerBound]) } ?? base
        let isImage = ["jpg", "jpeg", "png", "webp", "gif", "heic"].contains(ext), isPDF = ext == "pdf"
        let lower = stem.lowercased()

        if lower.hasPrefix("rule_") {
            guard isPDF else { return .skip("rType") }
            guard let exp = expansion(String(stem.dropFirst(5))) else { return .skip("rExp") }
            return .asset(.rule, keys: exp.boxes.map { "rule:\($0):\(exp.edition)" })
        }
        if let backup = Self.backup(stem, isImage: isImage, isPDF: isPDF) { return backup }
        guard isImage else { return .skip("rType") }
        for (prefix, kind) in [("icon_", Kind.icon), ("cover_", Kind.cover)] where lower.hasPrefix(prefix) {
            guard let exp = expansion(String(stem.dropFirst(prefix.count))) else { return .skip("rExp") }
            let combined = kind == .icon && exp.boxes.count > 1 ? "c" : ""
            return .asset(kind, keys: exp.boxes.map { "\(kind == .icon ? "icon" : "cover"):\($0):\(combined)\(exp.edition)" })
        }
        if lower.hasPrefix("setup_") {
            let piece = Self.plain(String(stem.dropFirst(6)))
            // a piece the table setup knows by name (web `setupTargets`, the bundle spells the tavern mat "tavermat")
            let known = "taver|nativevillage|island|pirate|traderoute|exile|favor|debt|sun|journey|minuscard|minuscoin|minuscost|twocost|"
                + "trashing|estatetoken|pluscard|cardtoken|plusaction|actiontoken|plusbuy|buytoken|pluscoin|cointoken|adventure|vp|victory|"
                + "pointtoken|bane|blackmarket|trash|embargo|obelisk|coffer|villager|cubes"
            guard piece.range(of: known, options: .regularExpression) != nil else { return .skip("rSetup") }
            return .asset(.setup, keys: ["setup:" + piece])
        }
        return cardKey(stem).map { Match.asset(.card, keys: [$0]) } ?? .skip("rCard")
    }

    /// A card picture's key: the backup's own name for a pile's card, only for a card the pile has (web `matchFile`),
    /// else the card's name in English or any language.
    private func cardKey(_ stem: String) -> String? {
        if let pile = stem.split(separator: "#").first, data.pileMembers(String(pile)).contains(stem) { return stem }
        // a backup writes "/" as "-": "Envious - Deluded#Envious" finds its card by the part after "#"
        if let part = stem.split(separator: "#").last, stem.contains("#"), let key = english[Self.plain(String(part))], key.contains("#") {
            return key
        }
        return english[Self.plain(stem)] ?? (data.cards[stem] != nil ? stem : nil) ?? names[Self.german(stem)] ?? names[Self.plain(stem)]
    }

    /// The backup's own format (web `exportPhotos`): the storage key with ":" written as "~", rulebooks as PDF, the rest as pictures.
    private static func backup(_ stem: String, isImage: Bool, isPDF: Bool) -> Match? {
        guard stem.contains("~") else { return nil }
        let key = stem.replacingOccurrences(of: "~", with: ":")
        let kinds = [("rule:", Kind.rule), ("icon:", .icon), ("cover:", .cover), ("setup:", .setup)]
        let kind = kinds.first { key.hasPrefix($0.0) }?.1 ?? .card
        return (kind == .rule ? isPDF : isImage) ? .asset(kind, keys: [key]) : .skip("rType")
    }
}

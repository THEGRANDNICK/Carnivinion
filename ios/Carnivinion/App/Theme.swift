import CoreText
import SwiftUI

/// Fonts, type colours and the fairground's fixed colours, the same as the web app (docs/DESIGN.md sections 5 and 6).
enum Theme {
    /// Registers the bundled fonts once at launch; no Info.plist entry needed.
    static func registerFonts() {
        for name in ["Figtree", "GrenzeGotisch"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    // Wood, gold and night: the stall and the wheel do not change with light and dark.
    static let wood = Color(hex: 0x7A5236)
    static let woodDark = Color(hex: 0x4E3321)
    static let woodLight = Color(hex: 0xC08A55)
    static let gold = Color(hex: 0xD6A032)
    static let cream = Color(hex: 0xF1E6C8)
    static let red = Color(hex: 0xA8322D)
    static let blue = Color(hex: 0x2F4F8F)
    static let green = Color(hex: 0x3F6B3A)
    static let plum = Color(hex: 0x6E3B63)
    static let ink = Color(hex: 0x2B1E14)

    /// The colour band of a card, by its types (web `TYPECOL`, `bandHTML`): at most three, Action only when alone.
    static func band(_ types: [String]) -> [Color] {
        var names = types.compactMap { typeColour[$0] }
        if names.count > 1 { names.removeAll { $0 == 0xEFE7D2 } }
        if names.isEmpty { names = [0xEFE7D2] }
        var unique: [Int] = []
        for name in names where !unique.contains(name) { unique.append(name) }
        return unique.prefix(3).map { Color(hex: $0) }
    }

    private static let typeColour: [String: Int] = [
        "Action": 0xEFE7D2, "Treasure": 0xF2C94C, "Victory": 0x7DBE5A, "Reaction": 0x5DA4E0, "Duration": 0xF08A3C,
        "Night": 0x3A3464, "Reserve": 0xC9A56B, "Curse": 0x9A5BC4, "Ruins": 0x93704F, "Shelter": 0xD2584A,
        "Event": 0xB9C0CC, "Landmark": 0x58B48E, "Project": 0xEE8BAE, "Way": 0x7FCBE6, "Trait": 0xA48BE0,
        "Ally": 0xE0BE78, "Prophecy": 0x6CC0D8, "Boon": 0xF4DE6A, "Hex": 0x9A5BC4, "State": 0xB9C0CC, "Artifact": 0xB9C0CC
    ]

    /// Whether dark text reads on a band colour.
    static func isLight(_ types: [String]) -> Bool {
        let first = types.compactMap { typeColour[$0] }.first { $0 != 0xEFE7D2 || types.count == 1 } ?? 0xEFE7D2
        return ![0x3A3464, 0x9A5BC4, 0x93704F, 0xD2584A].contains(first)
    }
}

extension Font {
    /// Grenze Gotisch, for titles and numbers on the fairground only.
    static func fair(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom("Grenze Gotisch", size: size, relativeTo: style).weight(.heavy)
    }

    /// Figtree, the text face; it grows with Dynamic Type.
    static func text(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Figtree", size: size, relativeTo: style)
    }
}

extension Color {
    init(hex: Int) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

import CoreText
import SwiftUI
import UIKit

/// Fonts and colours of the web app (index.html `:root`), so the app looks the same (docs/DESIGN.md).
enum Theme {
    /// Registers the bundled fonts once at launch; no Info.plist entry needed.
    static func registerFonts() {
        let names = ["AlegreyaSans-Regular", "AlegreyaSans-Medium", "AlegreyaSans-Bold", "AlegreyaSans-ExtraBold",
                     "GrenzeGotisch", "Grenze"]
        for name in names {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// The one spacing scale of the app (docs/DESIGN.md section 4); every gap and margin is one of these.
    enum Space {
        /// Inside a label: a title and its hint.
        static let xs: CGFloat = 4
        /// Small neighbours: buttons in a row, a heading and its panel, a panel and its hint.
        static let s: CGFloat = 8
        /// Inside a panel (row and content padding), between the cards of a list and the parts of a sheet.
        static let m: CGFloat = 12
        /// The side margin of every page and sheet.
        static let l: CGFloat = 16
        /// Above a section heading.
        static let xl: CGFloat = 24
        /// Above a group title and at the end of a page.
        static let xxl: CGFloat = 32
        /// Above the first content of every tab: the header with its garland takes its own room, this is the gap under it.
        static let garland: CGFloat = l
    }

    // Fixed colours: wood, gold, the stall and the wheel look the same by day and by night.
    static let wood = Color(hex: 0x7A5236)
    static let woodDark = Color(hex: 0x4E3321)
    static let woodMid = Color(hex: 0x6B4630)
    static let woodLight = Color(hex: 0x9A6B45)
    static let gold = Color(hex: 0xD6A032)
    static let goldInk = Color(hex: 0x3A2606)
    static let paleGold = Color(hex: 0xF6D98E)
    /// Light planed wood of chips, sliders and stepper buttons.
    static let lightWood = LinearGradient(colors: [Color(hex: 0xE6BD86), Color(hex: 0xBE8A55)], startPoint: .top, endPoint: .bottom)
    static let cream = Color(hex: 0xF1E6C8)
    static let paper = Color(hex: 0xFBF6E9)
    static let red = Color(hex: 0xA8322D)
    /// Red for text: lighter on the dark surface so it stays readable (DESIGN §5).
    static let redText = Color(light: 0xA8322D, dark: 0xE8746A)
    static let redDark = Color(hex: 0x6E1F1B)
    static let blue = Color(hex: 0x2F4F8F)
    static let green = Color(hex: 0x3F6B3A)
    static let plum = Color(hex: 0x6E3B63)
    static let ink = Color(hex: 0x2B1E14)
    /// The dark brown shadow under the Go medallion and the tab bar.
    static let shade = Color(hex: 0x1E1208)

    // Colours that change at night, like the web's `prefers-color-scheme: dark`.
    static let sky1 = Color(light: 0xB9D4E6, dark: 0x161B36)
    static let sky2 = Color(light: 0xEFE3C6, dark: 0x3B2F4A)
    static let surface = Color(light: 0xFBF6E9, dark: 0x2A2533)
    static let sunk = Color(light: 0xEFE5CF, dark: 0x221E2B)
    static let text = Color(light: 0x2B2118, dark: 0xF1E8D6)
    static let muted = Color(light: 0x6B5A47, dark: 0xBBA98E)
    static let line = Color(light: 0xDDCCA9, dark: 0x463D4E)
    static let royal = Color(light: 0x2F4F8F, dark: 0x9DB4EA)
    static let royalInk = Color(light: 0xFFFFFF, dark: 0x161B36)
    static let halo = Color(light: 0xE9EDF3, dark: 0x151636)

    /// The colour band of a card, by its types (web `TYPECOL`, `bandHTML`): at most three, Action only when alone.
    static func band(_ types: [String]) -> [Color] { bandHexes(types).map { Color(hex: $0) } }

    private static func bandHexes(_ types: [String]) -> [Int] {
        var names = types.compactMap { typeColour[$0] }
        if names.count > 1 { names.removeAll { $0 == 0xEFE7D2 } }
        if names.isEmpty { names = [0xEFE7D2] }
        var unique: [Int] = []
        for name in names where !unique.contains(name) { unique.append(name) }
        return Array(unique.prefix(3))
    }

    private static func isDark(_ hex: Int) -> Bool {
        func linear(_ shift: Int) -> Double {
            let c = Double((hex >> shift) & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0) < 0.18   // where black and white text have the same contrast
    }

    /// Whether the card's first band colour is dark (Night), so its name needs light text (WCAG: 4.5 : 1).
    static func bandIsDark(_ types: [String]) -> Bool {
        guard let hex = bandHexes(types).first else { return false }
        return isDark(hex)
    }

    /// A band of a dark and a light colour (Night and Duration): neither ink nor paper reads on both halves.
    static func bandIsMixed(_ types: [String]) -> Bool {
        let dark = bandHexes(types).map(isDark)
        return dark.contains(true) && dark.contains(false)
    }

    /// The text colour on a card's name band: ink, or paper on a dark band.
    static func bandText(_ types: [String]) -> Color { bandIsDark(types) ? paper : ink }

    private static let typeColour: [String: Int] = [
        "Action": 0xEFE7D2, "Treasure": 0xF2C94C, "Victory": 0x7DBE5A, "Reaction": 0x5DA4E0, "Duration": 0xF08A3C,
        "Night": 0x3A3464, "Reserve": 0xC9A56B, "Curse": 0x9A5BC4, "Ruins": 0x93704F, "Shelter": 0xD2584A,
        "Event": 0xB9C0CC, "Landmark": 0x58B48E, "Project": 0xEE8BAE, "Way": 0x7FCBE6, "Trait": 0xA48BE0,
        "Ally": 0xE0BE78, "Prophecy": 0x6CC0D8, "Boon": 0xF4DE6A, "Hex": 0x9A5BC4, "State": 0xB9C0CC, "Artifact": 0xB9C0CC
    ]
}

extension Font {
    /// Grenze Gotisch: titles, signs and numbers on the fairground.
    static func fair(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom("Grenze Gotisch", size: size, relativeTo: style).weight(.heavy)
    }

    /// Grenze: card names, like the web's piles and tiles.
    static func card(_ size: CGFloat, relativeTo style: Font.TextStyle = .headline) -> Font {
        .custom("Grenze", size: size, relativeTo: style).weight(.bold)
    }

    /// Alegreya Sans, the web's text face; it grows with Dynamic Type.
    static func text(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Alegreya Sans", size: size, relativeTo: style)
    }
}

/// A text that at the largest text sizes gets smaller rather than broken inside a word ("Landschaftsfe-st"):
/// the first size whose longest word fits the line.
struct WholeWords: View {
    let text: String
    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ text: String) { self.text = text }

    var body: some View {
        if typeSize.isAccessibilitySize {
            ViewThatFits(in: .horizontal) {
                ForEach(DynamicTypeSize.allCases.filter { $0 >= .large && $0 <= typeSize }.reversed(), id: \.self) { size in
                    // its ideal width is that of its longest word, so a size where a word would break does not fit
                    ZStack(alignment: .leading) {
                        ForEach(words, id: \.self) { Text($0).lineLimit(1).fixedSize().hidden() }
                        Text(text).frame(idealWidth: 1)
                    }
                    .dynamicTypeSize(size)
                }
            }
        } else {
            Text(text)
        }
    }

    private var words: [String] { Set(text.lineWords).sorted() }
}

extension String {
    /// The parts a line can break between: words, and the halves of a hyphenated one.
    var lineWords: [String] {
        replacingOccurrences(of: "-", with: "- ").components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
    }

    /// A name of two parts with the line break set between them ("Wohlhabendes\nDorf"), so a part too long for its line
    /// shrinks instead of breaking inside; nil for any other name.
    var twoLines: String? {
        if contains(" / ") { return replacingOccurrences(of: " / ", with: " /\n") }   // a split pile
        return lineWords.count == 2 ? lineWords.joined(separator: "\n") : nil
    }
}

extension DynamicTypeSize {
    /// Neighbours in a row; at the largest text sizes one under the other, so none is squeezed.
    func row(spacing: CGFloat) -> AnyLayout {
        isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))
    }
}

/// Scrolls at the largest text sizes, and at the others if need be, where a small sheet's or popover's text is higher than the screen.
struct LargeTextScroll: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        if typeSize.isAccessibilitySize { ScrollView { content } } else {
            ViewThatFits(in: .vertical) { content; ScrollView { content } }
        }
    }
}

extension Color {
    init(hex: Int) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// One colour by day, another at night.
    init(light: Int, dark: Int) {
        self.init(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

extension View {
    /// A card name on its striped band: paper on a dark band; on a dark-and-light band paper with a dark outline.
    func bandName(_ types: [String]) -> some View {
        let outline = Theme.bandIsMixed(types)
        return foregroundStyle(outline ? Theme.paper : Theme.bandText(types)).modifier(NameOutline(on: outline))
    }
}

/// The dark outline of a name on a mixed band; left off elsewhere, since even a clear shadow is drawn offscreen.
private struct NameOutline: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on {
            content.shadow(color: .black.opacity(0.9), radius: 0.7).shadow(color: .black.opacity(0.9), radius: 0.7)
        } else {
            content
        }
    }
}

import Foundation

/// The UI text for a key from Localizable.xcstrings (exported from the web app).
/// No format processing, so "%" in texts is safe; placeholders look like {n}.
func t(_ key: String, _ values: [String: String] = [:]) -> String {
    var text = Lang.bundle.localizedString(forKey: key, value: nil, table: nil)
    for (name, value) in values { text = text.replacingOccurrences(of: "{\(name)}", with: value) }
    return text
}

enum Lang {
    /// "de" or "en" as picked in the app (web `langsel`); empty follows the phone's language. Kept by `AppModel.setLanguage`.
    nonisolated(unsafe) static var chosen = "" {
        didSet { cached = nil }
    }
    nonisolated(unsafe) private static var cached: Bundle?

    static var code: String { chosen.isEmpty ? (Bundle.main.preferredLocalizations.first == "en" ? "en" : "de") : chosen }

    /// Index into the [English, German] arrays of the card data; German unless the app runs in English.
    static var index: Int { code == "en" ? 0 : 1 }

    /// The strings of the chosen language.
    static var bundle: Bundle {
        if let cached { return cached }
        let bundle = Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        cached = bundle
        return bundle
    }

    static func pick(_ values: [String?]) -> String {
        let i = index
        return (i < values.count ? values[i] : nil) ?? values.first.flatMap { $0 } ?? ""
    }

    /// Card texts carry a little HTML from the web app; shown as plain lines here, the divider (`<line>`, `<hr>`) as a paragraph break.
    static func plain(_ html: String) -> String {
        html.replacingOccurrences(of: "<line>|<hr>", with: "\n\n", options: .regularExpression)
            .replacingOccurrences(of: "<br>|<n>", with: "\n", options: .regularExpression)
            // the web's symbols as words, like the "Coin" the texts write out themselves
            .replacingOccurrences(of: "<\\*?VP\\*?>", with: t("vpShort"), options: .regularExpression)
            .replacingOccurrences(of: "<*COIN*>", with: "Coin")
            .replacingOccurrences(of: "<*POTION*>", with: t("potionShort"))
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)   // "<br><line><br>": one paragraph break
    }
}

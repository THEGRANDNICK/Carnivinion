import Foundation

/// The UI text for a key from Localizable.xcstrings (exported from the web app).
/// No format processing, so "%" in texts is safe; placeholders look like {n}.
func t(_ key: String, _ values: [String: String] = [:]) -> String {
    var text = Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    for (name, value) in values { text = text.replacingOccurrences(of: "{\(name)}", with: value) }
    return text
}

enum Lang {
    /// Index into the [English, German] arrays of the card data; German unless the app runs in English.
    static var index: Int { Bundle.main.preferredLocalizations.first == "en" ? 0 : 1 }

    static func pick(_ values: [String?]) -> String {
        let i = index
        return (i < values.count ? values[i] : nil) ?? values.first.flatMap { $0 } ?? ""
    }

    /// Card texts carry a little HTML from the web app; shown as plain lines here.
    static func plain(_ html: String) -> String {
        html.replacingOccurrences(of: "<br>|<n>|<hr>|\n", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    }
}

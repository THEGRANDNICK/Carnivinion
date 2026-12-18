import Foundation

/// When a game was dealt, as people say it (docs/DESIGN.md §14): "heute 15:37", "Fr 18. Dez 15:37", "Fri 18 Dec 15:37";
/// always 24-hour time, the year only when it is not this one.
enum GameDate {
    static func text(_ date: Date, now: Date = Date(), today: String, language: String, calendar: Calendar = .current) -> String {
        let german = language == "de"
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: german ? "de_DE" : "en_GB")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        let day = (german ? "ccc d'#' MMM" : "ccc d MMM") + (sameYear ? "" : " y")
        formatter.dateFormat = (calendar.isDate(date, inSameDayAs: now) ? "'\(today)'" : day) + " HH:mm"
        // German short months end in a dot ("Dez."), which reads clumsy before the time; the day keeps its own
        return formatter.string(from: date).replacingOccurrences(of: ".", with: "").replacingOccurrences(of: "#", with: ".")
    }
}

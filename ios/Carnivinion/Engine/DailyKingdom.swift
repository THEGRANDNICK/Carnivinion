import Foundation

/// The kingdom of the day: one of the recommended kingdoms, the same all day. A new day takes one that was not shown yet;
/// once every one had its turn, the round starts again (#88). Stored in settings.json.
struct DailyKingdom: Codable, Equatable {
    /// The day of `name`, "2026-12-20".
    var day = ""
    var name = ""
    /// The kingdoms shown in this round, by name.
    var shown: [String] = []

    /// Today's kingdom among `names` (those that fit the owned boxes), picking a new one on a new day.
    mutating func pick<R: RandomNumberGenerator>(from names: [String], today: String, using rng: inout R) -> String? {
        guard !names.isEmpty else { return nil }
        if day == today, names.contains(name) { return name }
        var left = names.filter { !shown.contains($0) }
        if left.isEmpty {
            // every one had its turn: start again, without yesterday's coming straight back
            shown = []
            left = names.count > 1 ? names.filter { $0 != name } : names
        }
        let pick = left.randomElement(using: &rng)!
        (day, name) = (today, pick)
        shown.append(pick)
        return pick
    }

    /// The local calendar day, "2026-12-20".
    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

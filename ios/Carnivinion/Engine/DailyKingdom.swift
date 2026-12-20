import Foundation

/// The kingdom of the day: one of the recommended kingdoms, the same all day and the same for everyone, in the app
/// and on the website (web `dailyIndex`). The days walk through a shuffled order of all kingdoms, so none comes back
/// before every one had its turn. Only the day decides, so the fields are kept just for older settings.json files.
struct DailyKingdom: Codable, Equatable {
    var day = ""
    var name = ""
    var shown: [String] = []

    /// Today's position among `count` kingdoms (web `dailyIndex`, same numbers bit for bit).
    static func index(day: String, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        // days since 1970-01-01 of the calendar date (H. Hinnant's days_from_civil)
        let (m, d) = (parts[1], parts[2]), y = parts[0] - (m <= 2 ? 1 : 0)
        let era = Int((Double(y) / 400).rounded(.down)), yoe = y - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        let dn = era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468
        // one shuffle per round of `count` days (mulberry32, seeded by the round)
        var a = UInt32(truncatingIfNeeded: Int((Double(dn) / Double(count)).rounded(.down)))
        func next() -> UInt32 {
            a = a &+ 0x6D2B_79F5
            var t = a
            t = (t ^ (t >> 15)) &* (t | 1)
            t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
            return t ^ (t >> 14)
        }
        var order = Array(0..<count)
        for i in stride(from: count - 1, to: 0, by: -1) { order.swapAt(i, Int(next() % UInt32(i + 1))) }
        return order[((dn % count) + count) % count]
    }

    /// The local calendar day, "2026-12-20".
    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

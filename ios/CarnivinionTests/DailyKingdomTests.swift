import XCTest
@testable import Carnivinion

/// The kingdom of the day: the same for everyone on a day, on the website too, and none again until every one had its turn.
final class DailyKingdomTests: XCTestCase {
    func testTheSameNumbersAsTheWebsite() {
        // computed with the website's dailyIndex
        XCTAssertEqual(DailyKingdom.index(day: "2026-12-20", count: 269), 210)
        XCTAssertEqual(DailyKingdom.index(day: "2026-12-21", count: 269), 25)
        XCTAssertEqual(DailyKingdom.index(day: "2027-01-01", count: 269), 59)
        XCTAssertEqual(DailyKingdom.index(day: "1970-01-01", count: 5), 2)
        XCTAssertEqual(DailyKingdom.index(day: "2026-02-28", count: 4), 2)
        XCTAssertEqual(DailyKingdom.index(day: "2026-03-01", count: 4), 0)
        XCTAssertEqual(DailyKingdom.index(day: "2026-12-20", count: 1), 0)
    }

    func testEveryKingdomOnceARound() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let start = (20442 / 269) * 269
        let picks = (0..<269).compactMap { k in
            DailyKingdom.index(day: DailyKingdom.dayKey(Date(timeIntervalSince1970: Double(start + k) * 86400), calendar: utc), count: 269)
        }
        XCTAssertEqual(Set(picks).count, 269)
    }

    func testNoKingdomsNoPick() {
        XCTAssertNil(DailyKingdom.index(day: "2026-12-20", count: 0))
    }

    func testOlderSettingsLoadWithoutIt() throws {
        let settings = try JSONDecoder().decode(Settings.self, from: Data(#"{"players":4}"#.utf8))
        XCTAssertEqual(settings.daily, DailyKingdom())
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        XCTAssertEqual(DailyKingdom.dayKey(Date(timeIntervalSince1970: 0), calendar: utc), "1970-01-01")
    }
}

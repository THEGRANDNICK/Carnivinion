import XCTest
@testable import Carnivinion

/// The kingdom of the day: the same all day, none again until every one had its turn, then a new round (#88).
final class DailyKingdomTests: XCTestCase {
    private let names = ["A", "B", "C", "D"]

    func testTheSameKingdomAllDay() {
        var daily = DailyKingdom(), rng = SeededGenerator(state: 7)
        let first = daily.pick(from: names, today: "2026-12-20", using: &rng)
        for _ in 0..<5 { XCTAssertEqual(daily.pick(from: names, today: "2026-12-20", using: &rng), first) }
    }

    func testNoneComesBackUntilAllWereShownThenItStartsAgain() {
        var daily = DailyKingdom(), rng = SeededGenerator(state: 3)
        let round = (1...4).compactMap { daily.pick(from: names, today: "2026-12-\($0)", using: &rng) }
        XCTAssertEqual(Set(round), Set(names), "four days show all four")
        let fifth = daily.pick(from: names, today: "2026-12-05", using: &rng)
        XCTAssertNotNil(fifth)
        XCTAssertNotEqual(fifth, round.last, "a new round does not repeat yesterday's")
        XCTAssertEqual(daily.shown, [fifth!], "the new round remembers only its own")
    }

    func testAKingdomThatNoLongerFitsIsReplacedTheSameDay() {
        var daily = DailyKingdom(day: "2026-12-20", name: "A", shown: ["A"]), rng = SeededGenerator(state: 1)
        let pick = daily.pick(from: ["B", "C"], today: "2026-12-20", using: &rng)
        XCTAssertTrue(["B", "C"].contains(pick ?? ""))
    }

    func testNothingWithoutRecommendedKingdoms() {
        var daily = DailyKingdom(), rng = SeededGenerator(state: 1)
        XCTAssertNil(daily.pick(from: [], today: "2026-12-20", using: &rng))
        XCTAssertEqual(daily, DailyKingdom())
    }

    func testOlderSettingsLoadWithoutIt() throws {
        let settings = try JSONDecoder().decode(Settings.self, from: Data(#"{"players":4}"#.utf8))
        XCTAssertEqual(settings.daily, DailyKingdom())
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        XCTAssertEqual(DailyKingdom.dayKey(Date(timeIntervalSince1970: 0), calendar: utc), "1970-01-01")
    }
}

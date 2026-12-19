import XCTest
@testable import Carnivinion

/// The podium ranks one quarter at a time; past quarters keep their top three.
final class SeasonTests: XCTestCase {
    private var berlin: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func game(_ p: [String], won w: [String], year: Int, month: Int, day: Int = 10) -> PlayedGame {
        let date = berlin.date(from: DateComponents(year: year, month: month, day: day, hour: 20))!
        return PlayedGame(result: GameResult(p: p, w: w), date: date, boxes: ["dominion"], mode: nil)
    }

    func testQuartersFollowTheMonths() {
        let cases = [(1, 1), (3, 1), (4, 2), (6, 2), (7, 3), (9, 3), (10, 4), (12, 4)]
        for (month, quarter) in cases {
            let date = berlin.date(from: DateComponents(year: 2026, month: month, day: 15))!
            XCTAssertEqual(Podium.Season(date, calendar: berlin), Podium.Season(year: 2026, quarter: quarter), "month \(month)")
        }
        XCTAssertEqual(Podium.Season(year: 2027, quarter: 1).label, "Q1 2027")
        XCTAssertLessThan(Podium.Season(year: 2026, quarter: 4), Podium.Season(year: 2027, quarter: 1))
    }

    func testANewSeasonStartsEveryoneAgain() {
        // Ann won the whole autumn; in winter Ben wins and leads, though Ann still has more wins in all
        let autumn = (1...6).map { game(["Ann", "Ben"], won: ["Ann"], year: 2026, month: 11, day: $0) }
        let winter = (1...3).map { game(["Ann", "Ben"], won: ["Ben"], year: 2027, month: 1, day: $0) }
        let now = Podium.Season(year: 2027, quarter: 1)
        XCTAssertEqual(Podium.leader(autumn + winter), "Ann", "over every game Ann still leads")
        XCTAssertEqual(Podium.leader(Podium.games(autumn + winter, in: now, calendar: berlin)), "Ben")
    }

    func testPastSeasonsKeepTheirTopThreeNewestFirst() {
        let summer = (1...3).map { game(["Ann", "Ben", "Cid", "Dan"], won: ["Cid"], year: 2026, month: 8, day: $0) }
        let autumn = (1...3).map { game(["Ann", "Ben"], won: ["Ann"], year: 2026, month: 10, day: $0) }
        let thin = [game(["Ann", "Ben"], won: ["Ben"], year: 2026, month: 2)]   // nobody ranked: left out
        let winter = [game(["Ann", "Ben"], won: ["Ben"], year: 2027, month: 1)]   // the current season: not past
        let past = Podium.pastSeasons(thin + summer + autumn + winter, now: Podium.Season(year: 2027, quarter: 1), calendar: berlin)
        XCTAssertEqual(past.map(\.season.label), ["Q4 2026", "Q3 2026"])
        XCTAssertEqual(past[0].top.map(\.name), ["Ann", "Ben"])
        XCTAssertEqual(past[1].top.count, 3, "only the top three")
        XCTAssertEqual(past[1].top.first?.name, "Cid")
    }
}

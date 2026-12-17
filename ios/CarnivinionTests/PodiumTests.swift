import XCTest
@testable import Carnivinion

final class PodiumTests: XCTestCase {
    private func game(_ p: [String], won w: [String], pts: [String: Double] = [:], hour: Int = 20, day: Int = 1,
                      boxes: [String] = ["dominion"], mode: String? = nil) -> PlayedGame {
        var parts = DateComponents(year: 2026, month: 12, day: day, hour: hour)
        parts.timeZone = TimeZone(identifier: "Europe/Berlin")
        return PlayedGame(result: GameResult(p: p, w: w, pts: pts), date: Calendar.current.date(from: parts)!, boxes: boxes, mode: mode)
    }

    private var berlin: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    func testOnlyPlayersWithPointsOrACrownPlayed() {
        let result = GameResult(p: ["Ann", "Ben", "Cid"], w: ["Cid"], pts: ["Ann": 30])
        XCTAssertEqual(result.played, ["Ann", "Cid"])
        XCTAssertEqual(GameResult(p: ["Ann", "Ben"]).played, ["Ann", "Ben"])
    }

    func testHighestPointsWinAndTiesShareUnlessCrownedByHand() {
        var result = GameResult(p: ["Ann", "Ben", "Cid"], pts: ["Ann": 30, "Ben": 30, "Cid": 12])
        result.autoCrown()
        XCTAssertEqual(result.w, ["Ann", "Ben"])
        result.manual = true
        result.w = ["Cid"]
        result.autoCrown()
        XCTAssertEqual(result.w, ["Cid"])
    }

    func testPerformanceRanksAndSharesTiedWins() {
        let games = [
            game(["Ann", "Ben"], won: ["Ann"]), game(["Ann", "Ben"], won: ["Ann"]),
            game(["Ann", "Ben", "Cid"], won: ["Ben", "Cid"], pts: ["Ann": 10, "Ben": 20, "Cid": 20]),
        ]
        let table = Podium.standings(games)
        XCTAssertEqual(table.map(\.name), ["Ann", "Cid", "Ben"], "one shared win in one game beats one in three")
        let ann = table[0], cid = table[1]
        XCTAssertEqual(ann.wins, 2)
        XCTAssertEqual(ann.expected, 0.5 + 0.5 + 1.0 / 3, accuracy: 1e-9)
        XCTAssertEqual(ann.score, (2 + 2) / (ann.expected + 2), accuracy: 1e-9)
        XCTAssertEqual(cid.actual, 0.5, accuracy: 1e-9)
        XCTAssertEqual(cid.best, 20)
        XCTAssertEqual(Podium.leader(games), "Ann")
        XCTAssertNil(Podium.leader(Array(games.prefix(2))), "nobody is ranked before three games")
    }

    func testTitles() {
        var games = [
            game(["Ann", "Ben"], won: ["Ann"], pts: ["Ann": 41, "Ben": 40], hour: 2, day: 1, mode: "cursed"),
            game(["Ann", "Ben"], won: ["Ann"], pts: ["Ann": 50, "Ben": 10], day: 2, boxes: ["seaside"]),
            game(["Ann", "Ben", "Cid", "Dan", "Eve"], won: ["Ann", "Eve"], day: 3),
        ]
        var players = Podium.players(games, owned: ["dominion", "seaside", "promo"], calendar: berlin)
        let ann = players["Ann"]!
        XCTAssertEqual(ann.earned, ["first", "curse", "close", "landslide", "nightowl", "diplomat", "bigtable", "streak", "collector",
                                    "points", "longwin"])
        XCTAssertEqual(ann.progress("unstoppable")?.0, 3)
        XCTAssertEqual(players["Ben"]!.earned, ["nightowl", "collector"], "playing every owned box is enough, winning is not needed")
        // a comeback after five losses, and the longest losing run held alone
        games = (1...5).map { game(["Ann", "Ben"], won: ["Ann"], day: $0) } + [game(["Ann", "Ben"], won: ["Ben"], pts: ["Ben": -1], day: 6)]
        players = Podium.players(games, owned: [], calendar: berlin)
        XCTAssertTrue(players["Ben"]!.earned.isSuperset(of: ["comeback", "longlose", "negative", "first"]))
        XCTAssertTrue(players["Ann"]!.earned.contains("unstoppable"))
    }

    func testShownTitlesFollowTheProfileElseTheBest() {
        let earned: Set<String> = ["first", "streak", "legend", "close"]
        XCTAssertEqual(Podium.shown(earned, picked: nil), ["legend", "close", "streak"])
        XCTAssertEqual(Podium.shown(earned, picked: ["first"]), ["first"])
        XCTAssertEqual(Podium.shown(earned, picked: []), [])
        XCTAssertEqual(Podium.shown(earned, picked: ["gone"]), ["legend", "close", "streak"])
    }

    func testNewsNamesTheNewLeaderAndGainedTitles() {
        let before = Podium.Fame(leader: "Ann", badges: ["Ann": ["first"]])
        let now = Podium.Fame(leader: "Ben", badges: ["Ann": ["first"], "Ben": ["first", "streak"]])
        let news = Podium.news(from: before, to: now)
        XCTAssertEqual(news.leader?.new, "Ben")
        XCTAssertEqual(news.leader?.old, "Ann")
        XCTAssertEqual(news.gained.map(\.id), ["first", "streak"])
        XCTAssertTrue(Podium.news(from: nil, to: now).gained.isEmpty, "the first snapshot only records")
    }

    func testResultDecodesTheWebsShape() throws {
        let json = #"{"p":["Ann","Ben"],"w":["Ann"],"pts":{"Ann":31.5},"manual":false,"t":1765900000000,"by":"Nick"}"#
        let result = try JSONDecoder().decode(GameResult.self, from: Data(json.utf8))
        XCTAssertEqual(result.pts["Ann"], 31.5)
        XCTAssertEqual(result.by, "Nick")
        XCTAssertEqual(try JSONDecoder().decode(GameResult.self, from: Data("{}".utf8)), GameResult())
    }
}

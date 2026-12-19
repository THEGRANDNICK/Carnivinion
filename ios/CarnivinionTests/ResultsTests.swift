import XCTest
@testable import Carnivinion

/// Recording results on the app model, like the web's `saveresult`, `renamePlayer`, `delplayer` and `clearhist`.
final class ResultsTests: XCTestCase {
    private var dir: URL!
    private var model: AppModel!
    private let kingdom = Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: [])

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        model = AppModel(data: RandomizerTests.data, directory: dir)
        model.settings.owned = ["dominion"]
    }

    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    /// "Save" waits for two players and a winner among them; the status line names what is missing.
    func testAResultNeedsTwoPlayersAndAWinner() {
        XCTAssertEqual(GameResult(p: ["Ann"], w: ["Ann"]).missing, "needPlayers")
        XCTAssertEqual(GameResult(p: ["Ann", "Ben"]).missing, "needWinner")
        XCTAssertEqual(GameResult(p: ["Ann", "Ben"], w: ["Cid"]).missing, "needWinner")
        XCTAssertNil(GameResult(p: ["Ann", "Ben"], w: ["Ben"]).missing)
    }

    func testSavingKeepsOnlyWhoPlayedAndRemembersTheNames() throws {
        let game = Game(kingdom: kingdom)
        model.history = [game]
        model.saveResult(GameResult(p: ["Ann", "Ben", "Cid"], w: ["Ann", "Zed"], pts: ["Ann": 30, "Ben": 20]), for: game.id)
        let result = try XCTUnwrap(model.history[0].result)
        XCTAssertEqual(result.p, ["Ann", "Ben"], "with points entered, who has none did not play")
        XCTAssertEqual(result.w, ["Ann"])
        XCTAssertGreaterThan(result.t, 0)
        XCTAssertEqual(model.settings.people, ["Ann", "Ben", "Cid"])
        XCTAssertEqual(model.settings.lastPlayers, ["Ann", "Ben", "Cid"])
        XCTAssertEqual(model.settings.players, 3)
        XCTAssertNil(model.fameNews, "like the web, the very first result only takes the snapshot")
        let next = Game(kingdom: kingdom)
        model.history.append(next)
        model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ben"]), for: next.id)
        XCTAssertNotNil(model.fameNews?.gained.first { $0.name == "Ben" && $0.id == "first" })
    }

    func testGamesWithAResultSurviveTheTrimAndTheNoResultSweep() {
        let kept = Game(kingdom: kingdom)
        model.history = [kept] + (0..<70).map { _ in Game(kingdom: kingdom) }
        model.history.swapAt(0, 70)
        model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ann"]), for: kept.id)
        model.deal(boxes: ["dominion"])
        XCTAssertTrue(model.history.contains { $0.id == kept.id })
        XCTAssertEqual(model.history.filter { $0.result == nil }.count, 60)
        model.deleteGamesWithoutResult()
        XCTAssertTrue(model.history.contains { $0.id == kept.id })
    }

    func testClearingEverythingKeepsFavouritesAndTheTable() {
        let table = Game(kingdom: kingdom), favourite = Game(kingdom: kingdom, favorite: true), played = Game(kingdom: kingdom)
        model.history = [table, favourite, played]
        model.currentGameID = table.id
        model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ann"]), for: played.id)
        model.clearHistory()
        XCTAssertEqual(model.history.map(\.id), [table.id, favourite.id])
    }

    func testRenamingMergesTwoNames() throws {
        let one = Game(kingdom: kingdom), two = Game(kingdom: kingdom)
        model.history = [one, two]
        model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ann"], pts: ["Ann": 30, "Ben": 20]), for: one.id)
        model.saveResult(GameResult(p: ["Anna", "Ben"], w: ["Ben"]), for: two.id)
        model.setShown("Anna", ["first"])
        model.renamePlayer("Anna", to: "Ann")
        XCTAssertEqual(model.history[1].result?.p, ["Ann", "Ben"])
        XCTAssertEqual(model.settings.people, ["Ann", "Ben"])
        XCTAssertEqual(model.settings.profiles["Ann"]?.show, ["first"])
        XCTAssertNil(model.settings.profiles["Anna"])
        XCTAssertEqual(Podium.standings(model.playedGames).first { $0.name == "Ann" }?.games, 2)
    }

    func testDeletingAPlayerDeletesTheirResults() {
        let one = Game(kingdom: kingdom), two = Game(kingdom: kingdom), open = Game(kingdom: kingdom)
        model.history = [one, two, open]
        model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ann"]), for: one.id)
        model.saveResult(GameResult(p: ["Ben", "Cid"], w: ["Cid"]), for: two.id)
        XCTAssertEqual(model.deletePlayer("Ann"), 1)
        XCTAssertEqual(model.history.map(\.id), [one.id, two.id, open.id], "the kingdoms stay, like on the website")
        XCTAssertEqual(model.history.map { $0.result != nil }, [false, true, false])
        XCTAssertFalse(model.settings.people.contains("Ann"))
    }

    func testRemovingAResultMakesTheGameOpenAgain() {
        let game = Game(kingdom: kingdom)
        model.history = [game]
        model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ann"]), for: game.id)
        model.removeResult(for: game.id)
        XCTAssertNil(model.history[0].result)
        XCTAssertEqual(model.gamesWithoutResult.count, 1)
    }

    func testAKingdomOnTheTableForThreeMinutesAsksForTheWinner() {
        let game = Game(kingdom: kingdom)
        model.history = [game]
        model.currentGameID = game.id
        for _ in 0..<11 { model.tablePassed(seconds: 15) }
        XCTAssertFalse(model.asksForResult, "2:45 at the table is not yet a game")
        model.tablePassed(seconds: 15)
        XCTAssertTrue(model.asksForResult)
        model.settings.askRes = false
        XCTAssertFalse(model.asksForResult)
        model.settings.askRes = true
        model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ann"]), for: game.id)
        XCTAssertFalse(model.asksForResult, "a result is already there")
    }
}

/// The home-screen widget's top three (#7).
final class PodiumSnapshotTests: XCTestCase {
    func testTheTopThreeRankedPlayers() {
        let date = Date()   // this season: the widget shows the current season's podium
        func game(_ w: String) -> PlayedGame {
            PlayedGame(result: GameResult(p: ["Ann", "Ben", "Cid", "Dan"], w: [w]), date: date, boxes: [], mode: nil)
        }
        let games = [game("Ann"), game("Ann"), game("Ben"), game("Cid"), game("Ann")]
        let snap = PodiumSnapshot(games: games, title: "Podium", empty: "", winsWord: "Siege")
        XCTAssertEqual(snap.top.map(\.name), ["Ann", "Ben", "Cid"])
        XCTAssertEqual(snap.top.first?.wins, 3)
        XCTAssertTrue(PodiumSnapshot(games: Array(games.prefix(2)), title: "", empty: "", winsWord: "").top.isEmpty,
                      "nobody is ranked before three games")
        let old = games.map { PlayedGame(result: $0.result, date: Date(timeIntervalSince1970: 0), boxes: [], mode: nil) }
        XCTAssertTrue(PodiumSnapshot(games: old, title: "", empty: "", winsWord: "").top.isEmpty, "a past season is not on the widget")
    }
}

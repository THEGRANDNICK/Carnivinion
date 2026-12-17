import Foundation
import Testing
@testable import Carnivinion

/// Results shared by `#s=` code or file: codes made by the website (index.html `packScores`, run in node) open in the app,
/// the app makes the same code, and merging counts like the web's "N games added · M already there".
struct ScoreShareTests {
    let codes = ShareCode(data: RandomizerTests.data)
    static let witch = "gAAAtLyUIcUNpuDUshKOZZlJAVOKABVs"
    /// Web `packScores` of two games: Ann, Ben, Cäci on the witch kingdom (12.5 points round to 13), then a shared crown.
    static let web = "UwABAQMDQW5uA0JlbgVDw6RjaQKC3Mq10GgHAT0IGxiAAAC0vJQhxQ2m4NSyEo5lmUkBU4oAFWyBhK9fAwMAAAA"
    /// The second game alone as part 2 of 3.
    static let webPart = "UwACAwIDQW5uA0JlbgGA2JvWz2gDAwAAAA"
    /// 25 games, deflated by the browser's `CompressionStream('deflate-raw')`.
    static let webDeflated = "UwEBAS3JwQbCcADH8a1_mSRJkkmSJDMzk2TylTVJkiRJ96Iue4a9VfQEHXq"
        + "Abr1Kh_1uHz7GJFlmlrfMpI-rm79_38_dsT1sK389jVPyMYXKAZVCdo"
        + "ijjahqJ9S0U-raGQ1tTFM7p6WFtnZBR5vgalO62hU97Zq-dsNAu2Wo3THS7hlrD3jaI772RKA9E2ovRNYf"
    /// The older text code `S1~…` (web `mergeScores`).
    static let webText = "UzF-QW5ufkJlbn5-bXhvMjBqazAhITAsMSExITcsOXxteG1laDcyOCEzLjAtMi5reS1ody1jbC0zMS1j"
        + "OC1idC1tOS05My1iYS1taC5hLmNsLS0tLS0tLS4uLjUuYSExLDAhMCE"

    private func game(_ ms: Double, _ kingdom: Kingdom?, _ res: GameResult?) -> Game {
        var game = Game(kingdom: kingdom ?? Kingdom(boxes: [], supply: [], landscapes: []))
        game.date = Date(timeIntervalSince1970: ms / 1000)
        game.result = res
        return game
    }

    private var twoGames: [Game] {
        [game(1_797_500_000_001, codes.decode(Self.witch),
              GameResult(p: ["Ann", "Ben", "Cäci"], w: ["Ann"], pts: ["Ann": 30, "Ben": -4, "Cäci": 12.5])),
         game(1_797_400_000_000, nil, GameResult(p: ["Ann", "Ben"], w: ["Ben", "Ann"]))]
    }

    @Test func aWebsiteCodeOpens() throws {
        let shared = try #require(ScoreShare.unpack(Self.web, codes: codes))
        #expect(shared.names == ["Ann", "Ben", "Cäci"])
        #expect((shared.part, shared.total) == (1, 1))
        #expect(shared.games.map(\.id) == ["h1797500000001", "h1797400000000"])
        #expect(shared.games[0].res == GameResult(p: ["Ann", "Ben", "Cäci"], w: ["Ann"], pts: ["Ann": 30, "Ben": -4, "Cäci": 13]))
        #expect(shared.games[0].kingdom == codes.decode(Self.witch))
        #expect(shared.games[1].res == GameResult(p: ["Ann", "Ben"], w: ["Ann", "Ben"]))
        #expect(shared.games[1].kingdom == nil)
    }

    @Test func theAppMakesTheWebsitesCode() {
        #expect(ScoreShare.pack(twoGames, codes: codes) == Self.web)
        #expect(ScoreShare.pack([twoGames[1]], part: 2, total: 3, codes: codes) == Self.webPart)
    }

    @Test func partsAndDeflatedCodes() throws {
        let part = try #require(ScoreShare.unpack(Self.webPart, codes: codes))
        #expect((part.part, part.total, part.games.count) == (2, 3, 1))
        let many = try #require(ScoreShare.unpack(Self.webDeflated, codes: codes))
        #expect(many.games.count == 25)
        #expect(many.games[24].id == "h1797086400000")
        #expect(many.games[24].res == GameResult(p: ["Ann", "Ben", "Cid"], w: ["Ann"], pts: ["Ann": 44, "Ben": 30, "Cid": 24]))
    }

    @Test func theAppsDeflatedCodeComesBack() throws {
        let games = (0..<25).map { i in
            game(1_797_000_000_000 + Double(i) * 3_600_000, nil,
                 GameResult(p: ["Ann", "Ben", "Cid"], w: [["Ann", "Ben", "Cid"][i % 3]],
                            pts: ["Ann": Double(20 + i), "Ben": 30, "Cid": Double(i)]))
        }
        let code = ScoreShare.pack(games, codes: codes)
        #expect(ShareCode.unbase64URL(code)?[1] == 1, "deflated")
        let back = try #require(ScoreShare.unpack(code, codes: codes))
        #expect(back.games.map(\.res) == games.compactMap(\.result))
        #expect(back.games.map(\.id) == games.map(\.syncKey))
    }

    @Test func theOlderTextCodeOpens() throws {
        let shared = try #require(ScoreShare.unpack(Self.webText, codes: codes))
        #expect(shared.names == ["Ann", "Ben"])
        #expect(shared.games.map(\.id) == ["h1797300000000", "h1797200000000"])
        #expect(shared.games[0].res == GameResult(p: ["Ann", "Ben"], w: ["Ben"], pts: ["Ann": 7, "Ben": 9]))
        #expect(shared.games[0].kingdom == nil)
        #expect(shared.games[1].res == GameResult(p: ["Ben", "Ann"], w: ["Ann"]))
        #expect(shared.games[1].kingdom?.supply.count == 10)
    }

    @Test func brokenCodesAreRefused() {
        #expect(ScoreShare.unpack("nonsense!", codes: codes) == nil)
        #expect(ScoreShare.unpack("UwAB", codes: codes) == nil)
        #expect(ScoreShare.unpack(String(Self.web.dropLast(12)), codes: codes) == nil)
    }

    /// Fable's cross-check: "nan" points would stop the history from saving; huge ids would overflow and crash.
    @Test func hostileCodesCannotHarm() throws {
        let nan = ShareCode.base64URL(Array("S1~Ann~~mxo20jk0!!0!0!nan".utf8))
        let shared = try #require(ScoreShare.unpack(nan, codes: codes))
        #expect(shared.games.first?.res.pts.isEmpty == true)
        #expect(ScoreShare.sane(.nan) == 0 && ScoreShare.sane(1e300) == 1_000_000 && ScoreShare.sane(-12.5) == -12.5)

        let huge: [UInt8] = [0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F]   // the largest step a reader takes
        var bytes: [UInt8] = [0x53, 0, 1, 1, 0, 0xAC, 0x02]                    // no names, 300 games
        for _ in 0..<300 { bytes += huge + [0, 0, 0] }
        #expect(ScoreShare.unpack(ShareCode.base64URL(bytes), codes: codes) == nil)
    }

    @Test func mergeCountsAddedAndKnown() throws {
        let shared = try #require(ScoreShare.unpack(Self.web, codes: codes))
        // the first game is here with a result, the second without one
        var history = [game(1_797_500_000_001, codes.decode(Self.witch), GameResult(p: ["Ann"], w: ["Ann"])),
                       game(1_797_400_000_000, nil, nil)]
        var people = ["Ann"]
        let counts = ScoreShare.merge(shared, into: &history, people: &people)
        #expect(counts == (added: 1, known: 1))
        #expect(history.count == 2)
        #expect(history[0].result == GameResult(p: ["Ann"], w: ["Ann"]), "a result already there stays")
        #expect(history[1].result?.w == ["Ann", "Ben"])
        #expect(people == ["Ann", "Ben", "Cäci"])

        var empty: [Game] = []
        #expect(ScoreShare.merge(shared, into: &empty, people: &people) == (added: 2, known: 0))
        #expect(empty.map(\.syncKey) == ["h1797500000001", "h1797400000000"])
        #expect(empty[0].kingdom == codes.decode(Self.witch))
        #expect(ScoreShare.merge(shared, into: &empty, people: &people) == (added: 0, known: 2), "nothing counted twice")
    }

    @Test func theFileIsTheWebsites() throws {
        let data = try #require(ScoreShare.file(twoGames, codes: codes))
        let code = try #require(ScoreShare.code(inFile: data))
        #expect(code == Self.web)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["type"] as? String == "carnivinion-scores")
        #expect(json["v"] as? Int == 2)
        let web = Data(#"{"type":"carnivinion-scores","v":2,"code":"\#(Self.web)"}"#.utf8)
        #expect(ScoreShare.code(inFile: web) == Self.web)
        #expect(ScoreShare.code(inFile: Data(#"{"type":"other","v":2,"code":"x"}"#.utf8)) == nil)
        #expect(ScoreShare.fileName(Date(timeIntervalSince1970: 1_797_500_000)).hasPrefix("carnivinion-2026-"))
    }

    @Test func theCodeDropsKingdomsBeforeGames() throws {
        #expect(ScoreShare.code([game(1, nil, nil)], codes: codes) == nil)
        let kingdom = codes.decode(Self.witch)
        // uneven times and points, so the code does not deflate away
        let many = (0..<400).map { (i: Int) -> Game in
            let ms: Double = 1_797_000_000_000 - Double(i * i * 7919 % 9_999_991)
            let pts: [String: Double] = ["Ann": Double(i * 37 % 101), "Ben": Double(i * 53 % 89)]
            return game(ms, kingdom, GameResult(p: ["Ann", "Ben", "Cid"], w: ["Ann"], pts: pts))
        }
        let result = try #require(ScoreShare.code(many, codes: codes))
        #expect(result.code.count <= 1300)
        #expect(result.total == 400)
        #expect(result.n < 400)
        let shared = try #require(ScoreShare.unpack(result.code, codes: codes))
        #expect(shared.games.count == result.n)
        #expect(shared.games.allSatisfy { $0.kingdom == nil })
    }

    private func makeModel() -> AppModel {
        AppModel(data: RandomizerTests.data, directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    }

    @Test func theModelMergesAndSaysHowMany() throws {
        let model = makeModel()
        let link = websiteURL + "#s=" + Self.web
        let code = try #require(ShareCode.value(of: "s", in: link))
        let shared = try #require(model.mergeScores(code))
        #expect(shared.games.count == 2)
        #expect(model.toast == "2 \(t("scoresMerged"))")
        #expect(model.history.filter { $0.result != nil }.count == 2)
        #expect(model.settings.people.contains("Cäci"))
        _ = model.mergeScores(Self.web)
        #expect(model.toast == "0 \(t("scoresMerged")) · 2 \(t("scoresKnown"))")
        #expect(model.mergeScores("nonsense") == nil)
    }

    @Test func aFavoriteIsKeptByNameAndOpens() throws {
        let model = makeModel()
        let kingdom = try #require(codes.decode(Self.witch))
        model.saveFavorite(kingdom, name: " Hexenkessel ")
        #expect(model.settings.favorites.map(\.name) == ["Hexenkessel"])
        #expect(model.history.isEmpty, "saved without playing")
        let back = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(model.settings))
        #expect(back.favorites == model.settings.favorites)
        #expect(try JSONDecoder().decode(Settings.self, from: Data("{}".utf8)).favorites.isEmpty, "an older file still loads")
        model.open(model.settings.favorites[0])
        #expect(model.currentGame?.kingdom == kingdom)
        #expect(model.tab == .kingdom)
    }
}

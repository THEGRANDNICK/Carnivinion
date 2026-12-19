import Foundation
import Testing
@testable import Carnivinion

/// The backup .zip like the website's (`exportPhotos` / `importFiles`), the seen-cards line and the first-run tour.
struct BackupTests {
    static let data = CardData.load()

    private func temporary() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }

    @Test func zipWriterIsReadBack() throws {
        #expect(ZipWriter.crc32(Data("123456789".utf8)) == 0xCBF4_3926)
        var bytes = Data()
        var writer = ZipWriter { bytes += $0 }
        let files = [("rule~seaside~2.pdf", Data("%PDF-1.4 test".utf8)), ("Königshof.jpg", Data([0, 1, 2, 255])), ("empty.json", Data())]
        for (name, data) in files { writer.add(name, data) }
        writer.finish()

        let reader = try #require(ZipReader(data: bytes))
        #expect(reader.entries.map(\.name) == files.map(\.0))
        for (entry, file) in zip(reader.entries, files) {
            #expect(reader.contents(of: entry) == file.1)
        }
    }

    @Test func backupNamesGiveBackTheirKeys() {
        let names = AssetNames(data: Self.data)
        #expect(names.classify("rule~seaside~2.pdf") == .asset(.rule, keys: ["rule:seaside:2"]))
        #expect(names.classify("icon~seaside~c2.jpg") == .asset(.icon, keys: ["icon:seaside:c2"]))
        #expect(names.classify("cover~intrigue~1.jpg") == .asset(.cover, keys: ["cover:intrigue:1"]))
        #expect(names.classify("setup~trash.jpg") == .asset(.setup, keys: ["setup:trash"]))
        #expect(names.classify("custom~1.jpg") == .asset(.card, keys: ["custom:1"]))
        #expect(names.classify("rule~seaside~2.jpg") == .skip("rType"))
        #expect(names.classify("cover~intrigue~1.pdf") == .skip("rType"))
    }

    /// A backup written here is taken in again: the rulebook under its key, the games json handed on for the model.
    @MainActor
    @Test func backupRoundTrip() async throws {
        let directory = temporary(), copy = temporary()
        defer { [directory, copy].forEach { try? FileManager.default.removeItem(at: $0) } }
        let source = Assets(directory: directory)
        let rulebook = try #require(Bundle(for: AssetsImportTests.self).url(forResource: "assets-fixture", withExtension: "zip"))
        _ = await source.importFiles([rulebook], names: AssetNames(data: Self.data))
        #expect(source.keys.contains("rule:seaside:2"))

        let json = Data(#"{"people":["Anna"],"games":[]}"#.utf8)
        let saved = await source.backup(["carnivinion-games.json": json])
        let zip = try #require(saved)
        let target = Assets(directory: copy)
        let report = await target.importFiles([zip], names: AssetNames(data: Self.data))

        #expect(target.keys == source.keys)
        #expect(report.backup["carnivinion-games.json"] == json)
        #expect(report.skipped.isEmpty && report.failed.isEmpty)
    }

    /// The website's games file: a game with the same id is replaced, the others added, newest first, nobody twice.
    @Test func gamesFileMergesWithoutDoubles() throws {
        let web = #"""
        {"people":["Anna","Ben"],"games":[
          {"id":"h1700000000000","k":{"v":2,"b":["dominion"],"s":["Village","Smithy"],"land":[],"bane":null,"boons":null,"col":true,
           "ts":1700000000000},"res":{"p":["Anna","Ben"],"w":["Anna"],"pts":{},"t":1700000100000}},
          {"id":"h1800000000000","k":{"v":2,"b":[],"s":[],"land":[],"ts":1800000000000},"res":{"p":["Ben"],"w":["Ben"],"t":1800000100000}}
        ]}
        """#
        let file = try JSONDecoder().decode(BackupGames.self, from: Data(web.utf8))
        var known = Game(kingdom: Kingdom(boxes: ["intrigue"], supply: ["Courtyard"], landscapes: []))
        known.date = Date(timeIntervalSince1970: 1_700_000_000)
        var history = [known]
        var people = ["Ben", "Cleo"]

        file.merge(into: &history, people: &people)
        file.merge(into: &history, people: &people)

        #expect(people == ["Ben", "Cleo", "Anna"])
        #expect(history.count == 2)
        #expect(history.map(\.syncKey) == ["h1800000000000", "h1700000000000"])
        #expect(history[1].id == known.id)
        #expect(history[1].kingdom.supply == ["Village", "Smithy"])
        #expect(history[1].kingdom.colony)
        #expect(history[1].result?.w == ["Anna"])

        // and written back in the same form, only games with a result
        let again = BackupGames(people: people, history: history + [Game(kingdom: known.kingdom)])
        #expect(again.games.map(\.id) == ["h1800000000000", "h1700000000000"])
        #expect(again.games[1].k?.s == ["Village", "Smithy"])
        let encoded = try #require(String(data: JSONEncoder().encode(again), encoding: .utf8))
        #expect(encoded.contains(#""land":[]"#) && encoded.contains(#""col":true"#))
    }

    /// Fable's cross-check: an empty kingdom or an older result in a backup keeps what is here; one bad game costs only itself.
    @Test func restoreKeepsWhatIsNewerHere() throws {
        let web = #"""
        {"games":[{"id":"h1700000000000","k":{"v":2,"b":[],"s":[],"land":[]},"res":{"p":["Ann"],"w":["Ann"],"t":5}},
                  {"id":"h1600000000000","res":{"p":["Ann"],"w":["Ann"],"pts":{"Ann":null},"t":1}},
                  {"id":"h1500000000000","res":{"p":["Ben"],"w":["Ben"],"t":1}}]}
        """#
        let file = try JSONDecoder().decode(BackupGames.self, from: Data(web.utf8))
        #expect(file.games.map(\.id) == ["h1700000000000", "h1500000000000"])
        var here = Game(kingdom: Kingdom(boxes: ["intrigue"], supply: ["Courtyard"], landscapes: []))
        here.date = Date(timeIntervalSince1970: 1_700_000_000)
        here.result = GameResult(p: ["Ben"], w: ["Ben"], t: 9)
        var history = [here], people: [String] = []
        file.merge(into: &history, people: &people)
        #expect(history.first { $0.id == here.id }?.kingdom.supply == ["Courtyard"])
        #expect(history.first { $0.id == here.id }?.result?.w == ["Ben"])
        #expect(history.count == 2)
    }

    @Test func restoredGamesReachTheModel() throws {
        let directory = temporary()
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(data: Self.data, directory: directory)
        var game = Game(kingdom: Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: []))
        game.result = GameResult(p: ["Anna", "Ben"], w: ["Ben"], t: 1)
        model.history = [game]
        model.settings.people = ["Anna", "Ben"]
        let files = model.backupFiles

        let other = AppModel(data: Self.data, directory: temporary())
        other.restore(files)
        other.restore(files)
        #expect(other.history.map(\.syncKey) == [game.syncKey])
        #expect(other.history.first?.result == game.result)
        #expect(other.settings.people == ["Anna", "Ben"])
    }

    @Test func seenCountAndReset() {
        var settings = Settings()
        settings.owned = ["dominion"]
        var engine = Randomizer(data: Self.data, settings: settings, rng: SeededGenerator(state: 1))
        let (none, all) = engine.seenCount()
        #expect(none == 0 && all > 10)
        engine.markSeen(["Village", "Smithy"])
        #expect(engine.seenCount().n == 2)
        engine.seen = SeenRotation()
        #expect(engine.seenCount().n == 0)
    }

    /// An older settings file deals the Black Market as before; the own deck is kept once picked.
    @Test func blackMarketDealsUnlessTheOwnDeckIsUsed() throws {
        let old = try JSONDecoder().decode(Settings.self, from: Data("{}".utf8))
        #expect(old.bmDraw && old.bmDeck.isEmpty)
        var own = old
        own.bmDraw = false
        own.bmDeck = ["Village", "Smithy"]
        let back = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(own))
        #expect(!back.bmDraw && back.bmDeck == ["Village", "Smithy"])
    }

    /// The tour shows on a fresh start only; whoever already has games (from before the tour existed) does not get it.
    @Test func tourOnlyForNewPlayers() throws {
        #expect(try JSONDecoder().decode(Settings.self, from: Data("{}".utf8)).tutSeen == false)
        let fresh = temporary(), existing = temporary()
        defer { [fresh, existing].forEach { try? FileManager.default.removeItem(at: $0) } }
        #expect(AppModel(data: Self.data, directory: fresh).showsTour)

        let model = AppModel(data: Self.data, directory: existing)
        model.history = [Game(kingdom: Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: []))]
        model.save()
        let again = AppModel(data: Self.data, directory: existing)
        #expect(!again.showsTour)
        again.tourAgain = true
        #expect(again.showsTour)
    }
}

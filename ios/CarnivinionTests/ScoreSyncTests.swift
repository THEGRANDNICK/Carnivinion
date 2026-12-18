import XCTest
@testable import Carnivinion

/// The friends' results file, merged like the website's `syncMerge` / `syncPayload`, plus the device list of #14.
final class ScoreSyncTests: XCTestCase {
    let codes = ShareCode(data: RandomizerTests.data)
    let hour = 3_600_000.0
    let now = 1_797_600_000_000.0

    /// A file as the website writes it: no `kind`, no `removed`.
    let webFile = """
    {"v":1,"people":["Ann","Ben"],"del":{"h3":1797500000000},"devices":{"dweb12345":{"name":"Ann","last":1797590000000}},
     "profiles":{"Ann":{"show":["first"],"t":5}},
     "games":[{"id":"h1797500000001","ts":1797500000001,"k":"gAAAtLyUIcUNpuDUshKOZZlJAVOKABVs",
               "res":{"p":["Ann","Ben"],"w":["Ann"],"pts":{"Ann":30,"Ben":20},"t":1797500100000}},
              {"id":"h3","ts":3,"k":null,"res":{"p":["Ann","Ben"],"w":["Ben"],"t":1797400000000}}]}
    """

    private func local(_ history: [Game] = [], state: SyncState = SyncState(), id: String = "dphone") -> SyncLocal {
        SyncLocal(state: state, history: history, people: [], profiles: [:], deviceID: id, deviceName: "Nico", kind: "iPhone · App",
                  now: now, decode: codes.decode, encode: codes.encode)
    }

    private func file(_ json: String) throws -> ScoreFile { try JSONDecoder().decode(ScoreFile.self, from: Data(json.utf8)) }

    func testAWebsiteFileComesIn() throws {
        var me = local()
        me.merge(try file(webFile))
        XCTAssertEqual(me.history.count, 1, "the deleted result h3 stays out")
        let game = try XCTUnwrap(me.history.first)
        XCTAssertEqual(game.syncKey, "h1797500000001")
        XCTAssertEqual(game.kingdom.supply.first, "Village")
        XCTAssertEqual(game.result?.w, ["Ann"])
        XCTAssertEqual(me.people, ["Ann", "Ben"])
        XCTAssertEqual(me.profiles["Ann"]?.show, ["first"])
        XCTAssertEqual(me.state.devices["dphone"], .init(name: "Nico", last: now, kind: "iPhone · App"))
        XCTAssertEqual(me.state.devices["dweb12345"]?.name, "Ann")
        let out = me.payload
        XCTAssertEqual(out.games.map(\.id), ["h1797500000001"])
        XCTAssertEqual(out.games.first?.k, "gAAAtLyUIcUNpuDUshKOZZlJAVOKABVs")
        XCTAssertEqual(out.del["h3"], 1_797_500_000_000)
    }

    func testAResultEnteredHereGoesOutAndANewerOneWins() throws {
        var game = Game(kingdom: Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: []))
        game.date = Date(timeIntervalSince1970: 1_797_500_000_001 / 1000)
        game.result = GameResult(p: ["Ann", "Ben"], w: ["Ben"], t: 1_797_500_000_000)
        XCTAssertEqual(game.syncKey, "h1797500000001")
        var me = local([game])
        me.merge(try file(webFile))
        XCTAssertEqual(me.history.count, 1, "the same game, not a second one")
        XCTAssertEqual(me.history[0].result?.w, ["Ann"], "the newer result from the file wins")
        let ours = Game(kingdom: Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: []),
                        result: GameResult(p: ["Cid"], w: ["Cid"], t: 9))
        me.history.append(ours)
        XCTAssertTrue(me.payload.games.contains { $0.id == ours.syncKey && $0.res.w == ["Cid"] })
    }

    func testADeletionElsewhereRemovesTheResultHereUnlessItIsNewer() throws {
        var old = Game(kingdom: Kingdom(boxes: [], supply: [], landscapes: []))
        old.syncID = "h3"
        old.result = GameResult(p: ["Ann"], w: ["Ann"], t: 1_797_400_000_000)
        var newer = old
        newer.id = UUID()
        newer.syncID = "h4"
        newer.result?.t = 1_797_550_000_000
        var me = local([old, newer])
        var remote = try file(webFile)
        remote.del["h4"] = 1_797_500_000_000
        me.merge(remote)
        XCTAssertNil(me.history.first { $0.syncKey == "h3" }?.result)
        XCTAssertNotNil(me.history.first { $0.syncKey == "h4" }?.result, "entered after the deletion")
    }

    func testClearingHistoryOnASyncedDeviceKeepsTheFriendsResults() throws {
        var state = SyncState()
        state.hideBefore = now
        var me = local(state: state)
        me.merge(try file(webFile))
        XCTAssertTrue(me.history.isEmpty, "older results are not loaded here again")
        XCTAssertEqual(me.payload.games.map(\.id), ["h1797500000001"], "but they stay in the file")
    }

    func testDevicesCheckInTwiceADayAndCanBeRemovedEverywhere() throws {
        var state = SyncState()
        state.devices["dphone"] = .init(name: "Nico", last: now - hour, kind: "iPhone · App")
        var me = local(state: state)
        me.merge(ScoreFile())
        XCTAssertEqual(me.state.devices["dphone"]?.last, now - hour, "no write just for starting the app")
        me.now += 13 * hour
        me.merge(ScoreFile())
        XCTAssertEqual(me.state.devices["dphone"]?.last, me.now)

        me.state.remove(device: "dweb12345", now: me.now)
        XCTAssertNil(me.state.devices["dweb12345"], "only known devices can be removed")
        me.merge(try file(webFile))
        me.state.remove(device: "dweb12345", now: me.now)
        XCTAssertEqual(me.state.shownDevices.map(\.id), ["dphone"])
        // the other phone reads the file: the removal is newer than its copy of the entry
        var other = local(id: "dother")
        other.merge(try file(webFile))
        other.merge(me.payload)
        XCTAssertNotNil(other.state.devices["dweb12345"]?.removed)
        // the old files still read, and an app without these fields only sees name and last
        let written = try JSONEncoder().encode(me.payload)
        XCTAssertEqual(try JSONDecoder().decode(ScoreFile.self, from: written), me.payload)
    }

    func testClaimingAKnownDeviceLeavesOneEntry() throws {
        var me = local(id: "dnew")
        me.merge(try file(webFile))
        me.state.remove(device: "dnew", now: me.now)
        me.claim("dweb12345")
        XCTAssertEqual(me.state.shownDevices.map(\.id), ["dweb12345"])
        XCTAssertEqual(me.state.devices["dweb12345"]?.name, "Nico")
    }

    /// A kingdom from the friends' file goes back out with the website's own code, so the two never take turns rewriting it.
    func testAKingdomFromTheFileKeepsItsCode() throws {
        let code = "gBAAVKXNcmc3iaRIGkRCDRQELOsMeJmAAyzppWGDQeJvAOg" // traits in the website's order, not sorted
        XCTAssertNotEqual(codes.encode(try XCTUnwrap(codes.decode(code))), code, "the fixture must need the fix")
        let json = """
        {"v":1,"people":["Ann"],"del":{},"devices":{},"profiles":{},
         "games":[{"id":"h1791997030421","ts":1791997030420,"k":"\(code)","res":{"p":["Ann"],"w":["Ann"],"t":5}}]}
        """
        var me = local()
        me.merge(try file(json))
        XCTAssertEqual(me.payload.games.first?.k, code)
        me.state.devices = try file(json).devices
        XCTAssertEqual(me.payload.normalized.games, try file(json).normalized.games, "nothing to write back")
    }

    /// A code this app cannot read goes back into the file as it came, not as nothing.
    func testAnUnreadableCodeIsKept() throws {
        let json = """
        {"v":1,"people":["Ann"],"del":{},"devices":{},"profiles":{},
         "games":[{"id":"h1","ts":1,"k":"zzzz-from-a-newer-website","res":{"p":["Ann"],"w":["Ann"],"t":5}}]}
        """
        var me = local()
        me.merge(try file(json))
        XCTAssertEqual(me.payload.games.first?.k, "zzzz-from-a-newer-website")
    }

    /// GitHub's commit list as the website reads it in `syncHistory`: date of the author, message without "Carnivinion – ".
    func testTheEarlierVersionsAreReadFromGitHubsCommitList() throws {
        let json = """
        [{"sha":"abc123","commit":{"author":{"name":"x","date":"2026-12-16T19:30:00Z"},"message":"Carnivinion – Nico"},"author":null},
         {"sha":"def456","commit":{"author":{"date":"2026-12-15T08:00:00Z"},"message":"Carnivinion - dab12cd3"}},
         {"sha":"ghi789","commit":{"author":{"date":"not a date"},"message":"Initial commit"}}]
        """
        let list = try SyncCommit.list(Data(json.utf8))
        XCTAssertEqual(list.map(\.sha), ["abc123", "def456", "ghi789"])
        XCTAssertEqual(list.map(\.by), ["Nico", "dab12cd3", "Initial commit"])
        XCTAssertEqual(list[0].date, Date(timeIntervalSince1970: 1_797_449_400))
        XCTAssertNil(list[2].date)
    }

    /// Restoring (web `syncRestore`) brings every result of the old version back with a new time, so it beats a later
    /// deletion everywhere, and keeps what was added since.
    func testRestoringAnOldVersionBringsItsResultsBackAndKeepsNewerOnes() throws {
        let old = try file(webFile)
        var state = SyncState()
        state.del = ["h1797500000001": now - hour, "h3": now - hour]
        state.hideBefore = now - 2 * hour
        var later = Game(kingdom: Kingdom(boxes: [], supply: [], landscapes: []))
        later.syncID = "h9"
        later.result = GameResult(p: ["Cid"], w: ["Cid"], t: now - hour)
        var me = local([later], state: state)
        XCTAssertEqual(me.restore(old), 2)
        XCTAssertNil(me.state.hideBefore)
        XCTAssertNil(me.state.del["h1797500000001"])
        XCTAssertNil(me.state.del["h3"])
        XCTAssertEqual(Set(me.history.map(\.syncKey)), ["h1797500000001", "h3", "h9"])
        XCTAssertEqual(me.history.first { $0.syncKey == "h3" }?.result?.w, ["Ben"])
        XCTAssertEqual(me.history.first { $0.syncKey == "h3" }?.result?.t, now, "a new time beats the deletion on every device")
        XCTAssertEqual(me.people, ["Ann", "Ben"])
        XCTAssertEqual(Set(me.payload.games.map(\.id)), ["h1797500000001", "h3", "h9"])
        // a device that still has the old deletion takes the restored results in
        var other = local(state: state, id: "dpad")
        var file = me.payload
        file.del = state.del
        other.merge(file)
        XCTAssertEqual(other.history.compactMap(\.result).count, 3)
    }
}

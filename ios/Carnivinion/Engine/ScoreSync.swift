import Foundation

/// The friends' shared results file `carnivinion-scores.json` in their GitHub repository, read and written like the website
/// (index.html `syncPayload` / `syncMerge`). Field names are the web's; fields are only ever added, `v` stays 1.
struct ScoreFile: Codable, Equatable {
    var v = 1
    var people: [String] = []
    /// Results deleted somewhere: game id → when (ms). A result entered later wins again.
    var del: [String: Double] = [:]
    var devices: [String: Device] = [:]
    var profiles: [String: Profile] = [:]
    var games: [Entry] = []

    struct Device: Codable, Equatable {
        var name = ""
        var last: Double = 0
        /// What kind of device, e.g. "iPhone · App" (#14).
        var kind: String?
        /// When it was removed from the list; a newer check-in brings it back (#14).
        var removed: Double?
    }

    struct Entry: Codable, Equatable {
        var id: String
        var ts: Double
        /// The kingdom as the website's `#c=` code, or nil.
        var k: String?
        var res: GameResult
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        v = try c.decodeIfPresent(Int.self, forKey: .v) ?? 1
        people = try c.decodeIfPresent([String].self, forKey: .people) ?? []
        del = try c.decodeIfPresent([String: Double].self, forKey: .del) ?? [:]
        devices = try c.decodeIfPresent([String: Device].self, forKey: .devices) ?? [:]
        profiles = try c.decodeIfPresent([String: Profile].self, forKey: .profiles) ?? [:]
        games = try c.decodeIfPresent([Entry].self, forKey: .games) ?? []
    }

    /// The same content in a fixed order, to tell whether anything changed.
    var normalized: ScoreFile {
        var copy = self
        copy.v = 1
        copy.games.sort { $0.id < $1.id }
        return copy
    }
}

/// What this device remembers about the shared file (web `ST.sync` without repo and token).
struct SyncState: Codable, Equatable {
    var del: [String: Double] = [:]
    var devices: [String: ScoreFile.Device] = [:]
    /// The games in the file last time, kept so results hidden here are not taken out of the file.
    var remoteGames: [ScoreFile.Entry] = []
    /// After "clear history" on a synced device: older results stay in the file but are not loaded here again.
    var hideBefore: Double?
    /// This device's name in the list.
    var name = ""
    var last: Double?
    var error: String?

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SyncState()
        del = try c.decodeIfPresent([String: Double].self, forKey: .del) ?? d.del
        devices = try c.decodeIfPresent([String: ScoreFile.Device].self, forKey: .devices) ?? d.devices
        remoteGames = try c.decodeIfPresent([ScoreFile.Entry].self, forKey: .remoteGames) ?? d.remoteGames
        hideBefore = try c.decodeIfPresent(Double.self, forKey: .hideBefore)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
        last = try c.decodeIfPresent(Double.self, forKey: .last)
        error = try c.decodeIfPresent(String.self, forKey: .error)
    }

    func isDeleted(_ entry: ScoreFile.Entry) -> Bool { del[entry.id].map { entry.res.t <= $0 } ?? false }

    /// The devices to show: not removed, newest first.
    var shownDevices: [(id: String, device: ScoreFile.Device)] {
        devices.filter { $0.value.removed == nil }.map { (id: $0.key, device: $0.value) }.sorted { $0.device.last > $1.device.last }
    }
}

/// Everything the sync reads and changes on this device.
struct SyncLocal {
    var state: SyncState
    var history: [Game]
    var people: [String]
    var profiles: [String: Profile]
    var deviceID: String
    var deviceName: String
    var kind: String
    var now: Double
    /// Turns a `#c=` code into a kingdom, and back.
    var decode: (String) -> Kingdom?
    var encode: (Kingdom) -> String

    /// Checks in at most twice a day, or when its name changed, so the list stays current without a commit on every start.
    private mutating func checkIn() {
        let me = state.devices[deviceID]
        if me == nil || now - (me?.last ?? 0) > 12 * 3_600_000 || me?.name != deviceName || me?.removed != nil {
            state.devices[deviceID] = .init(name: deviceName, last: now, kind: kind)
        }
    }

    /// Takes in what the file holds (web `syncMerge`).
    mutating func merge(_ remote: ScoreFile) {
        state.remoteGames = remote.games
        for (id, ts) in remote.del where ts > (state.del[id] ?? -1) { state.del[id] = ts }
        for (name, profile) in remote.profiles where profile.t > (profiles[name]?.t ?? -1) { profiles[name] = profile }
        for (id, device) in remote.devices where device.last > (state.devices[id]?.last ?? -1) { state.devices[id] = device }
        checkIn()
        for name in remote.people where !people.contains(name) { people.append(name) }
        for entry in remote.games where !state.isDeleted(entry) {
            let index = history.firstIndex { $0.syncKey == entry.id }
            if let hide = state.hideBefore, entry.res.t <= hide, index == nil { continue }
            if let index {
                if history[index].result == nil || entry.res.t > (history[index].result?.t ?? 0) { history[index].result = entry.res }
            } else {
                var game = Game(kingdom: entry.k.flatMap(decode) ?? Kingdom(boxes: [], supply: [], landscapes: []))
                game.date = Date(timeIntervalSince1970: entry.ts / 1000)
                game.syncID = entry.id
                game.result = entry.res
                history.append(game)
            }
        }
        // results removed somewhere else disappear here too
        for index in history.indices {
            if let result = history[index].result, let gone = state.del[history[index].syncKey], result.t <= gone {
                history[index].result = nil
            }
        }
        history.sort { $0.date > $1.date }
    }

    /// What this device writes back (web `syncPayload`).
    var payload: ScoreFile {
        var file = ScoreFile()
        file.people = people
        file.del = state.del
        file.devices = state.devices
        file.profiles = profiles
        let local = Set(history.map(\.syncKey))
        let kept = state.hideBefore == nil ? [] : state.remoteGames.filter { !local.contains($0.id) && !state.isDeleted($0) }
        // a kingdom that came from the file keeps the website's code: the same cards, but traits may be in another order
        let theirs = Dictionary(state.remoteGames.compactMap { e in e.k.map { (e.id, $0) } }, uniquingKeysWith: { a, _ in a })
        let mine = history.compactMap { game -> ScoreFile.Entry? in
            guard let result = game.result else { return nil }
            // a code this app cannot read (a newer version, unknown cards) goes back as it came
            let code = game.kingdom.supply.isEmpty ? theirs[game.syncKey]
                : theirs[game.syncKey].flatMap { decode($0) == game.kingdom ? $0 : nil } ?? encode(game.kingdom)
            let entry = ScoreFile.Entry(id: game.syncKey, ts: (game.date.timeIntervalSince1970 * 1000).rounded(), k: code, res: result)
            return state.isDeleted(entry) ? nil : entry
        }
        file.games = (kept + mine).sorted { $0.id < $1.id }
        return file
    }

    /// "Which device is this?" after connecting: picking a known entry keeps the list free of doubles (#14).
    mutating func claim(_ id: String) {
        deviceID = id
        state.devices[id] = .init(name: deviceName, last: now, kind: kind)
    }
}

extension SyncState {
    /// Takes a device off the list on every device: the newer `last` wins the merge (#14).
    mutating func remove(device id: String, now: Double) {
        guard var device = devices[id] else { return }
        device.removed = now
        device.last = now
        devices[id] = device
    }
}

/// One earlier version of the shared file: a GitHub commit that changed it (web `syncHistory`).
struct SyncCommit: Equatable, Identifiable {
    var sha: String
    var date: Date?
    /// Who wrote it: the commit message without "Carnivinion – ".
    var by: String
    var id: String { sha }

    /// GitHub's list of commits (`/commits?path=…`), newest first as GitHub sends it.
    static func list(_ data: Data) throws -> [SyncCommit] {
        struct Item: Decodable {
            struct Commit: Decodable {
                struct Author: Decodable { var date: String? }
                var author: Author?
                var message: String?
            }
            var sha: String
            var commit: Commit
        }
        let dates = ISO8601DateFormatter()
        return try JSONDecoder().decode([Item].self, from: data).map { item in
            let message = item.commit.message ?? ""
            let prefix = message.range(of: #"^Carnivinion\s*[–-]\s*"#, options: .regularExpression)
            return SyncCommit(sha: item.sha, date: item.commit.author?.date.flatMap(dates.date(from:)),
                              by: prefix.map { String(message[$0.upperBound...]) } ?? message)
        }
    }
}

extension SyncLocal {
    /// Brings back every result of an earlier version for everyone (web `syncRestore`): each gets a new time, so it beats
    /// any later deletion on every device; nothing added since then is lost. Returns how many results it brought back.
    mutating func restore(_ old: ScoreFile) -> Int {
        var back = ScoreFile()
        back.people = old.people
        back.games = old.games.map { entry in
            var entry = entry
            entry.res.t = now
            state.del[entry.id] = nil
            return entry
        }
        state.hideBefore = nil
        merge(back)
        for entry in back.games {
            if let index = history.firstIndex(where: { $0.syncKey == entry.id }) { history[index].result = entry.res }
        }
        return back.games.count
    }
}

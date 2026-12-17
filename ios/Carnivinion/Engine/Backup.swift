import Foundation

/// `carnivinion-games.json` in the backup .zip, as the website writes and reads it (index.html `exportPhotos`, `importFiles`):
/// everyone who played and the games with a result, each in the web's history form `{id, k, res}`.
struct BackupGames: Codable {
    var people: [String] = []
    var games: [Entry] = []

    struct Entry: Codable {
        var id: String
        var k: WebKingdom?
        var res: GameResult?
    }

    init(people: [String], history: [Game]) {
        self.people = people
        games = history.filter { $0.result != nil }.map { game in
            Entry(id: game.syncKey, k: WebKingdom(game.kingdom, ts: (game.date.timeIntervalSince1970 * 1000).rounded()), res: game.result)
        }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        people = try c.decodeIfPresent([String].self, forKey: .people) ?? []
        // one broken game (the web writes NaN points as null) must not cost all the others
        games = (try c.decodeIfPresent([Lossy].self, forKey: .games) ?? []).compactMap(\.entry)
    }

    private struct Lossy: Decodable {
        let entry: Entry?
        init(from decoder: Decoder) { entry = try? Entry(from: decoder) }
    }

    /// Takes the games in like the website: one with the same id is replaced, the others are added; newest first.
    func merge(into history: inout [Game], people known: inout [String]) {
        for name in people where !known.contains(name) { known.append(name) }
        for entry in games {
            let kingdom = entry.k?.kingdom ?? Kingdom(boxes: [], supply: [], landscapes: [])
            if let index = history.firstIndex(where: { $0.syncKey == entry.id }) {
                // stricter than the web: an empty kingdom or an older result never wipes what is here
                if !kingdom.supply.isEmpty { history[index].kingdom = kingdom }
                if let res = entry.res, res.t >= history[index].result?.t ?? 0 { history[index].result = res }
                continue
            }
            var game = Game(kingdom: kingdom)
            let ms = entry.k?.ts ?? Double(entry.id.dropFirst()) ?? 0
            game.date = Date(timeIntervalSince1970: ms / 1000)
            game.syncID = entry.id
            game.result = entry.res
            history.append(game)
        }
        history.sort { $0.date > $1.date }
    }
}

/// The website's kingdom object `k` (v2) with its own field names.
struct WebKingdom: Codable {
    var v = 2
    var b: [String] = []
    var s: [String] = []
    var land: [String] = []
    var locked: [String] = []
    var players: Int?
    var mode: String?
    var rec: String?
    var bane: String?
    var army: String?
    var ferry: String?
    var mouse: String?
    var river: String?
    var ally: String?
    var proph: String?
    var obel: String?
    var boons: [String]?
    var traits: [String: String]?
    var col = false
    var shel = false
    var start: String?
    var ts: Double?

    init(_ kingdom: Kingdom, ts: Double) {
        (b, s, land, locked, players, mode, rec) = (kingdom.boxes, kingdom.supply, kingdom.landscapes, kingdom.locked, kingdom.players,
                                                    kingdom.mode, kingdom.recommended)
        (bane, army, ferry, mouse, river, ally, proph, obel) = (kingdom.bane, kingdom.army, kingdom.ferry, kingdom.mouse, kingdom.river,
                                                                kingdom.ally, kingdom.prophecy, kingdom.obelisk)
        (boons, traits, col, shel, start) = (kingdom.boons, kingdom.traits, kingdom.colony, kingdom.shelters, kingdom.start)
        self.ts = ts
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // a field of another type is left out instead of refusing the whole file
        func text(_ key: CodingKeys) -> String? { try? c.decodeIfPresent(String.self, forKey: key) }
        func list(_ key: CodingKeys) -> [String] { (try? c.decodeIfPresent([String].self, forKey: key)) ?? [] }
        (b, s, land, locked) = (list(.b), list(.s), list(.land), list(.locked))
        (mode, rec, start) = (text(.mode), text(.rec), text(.start))
        (bane, army, ferry, mouse, river) = (text(.bane), text(.army), text(.ferry), text(.mouse), text(.river))
        (ally, proph, obel) = (text(.ally), text(.proph), text(.obel))
        boons = list(.boons)
        traits = try? c.decodeIfPresent([String: String].self, forKey: .traits)
        players = try? c.decodeIfPresent(Int.self, forKey: .players)
        col = (try? c.decodeIfPresent(Bool.self, forKey: .col)) ?? false
        shel = (try? c.decodeIfPresent(Bool.self, forKey: .shel)) ?? false
        ts = try? c.decodeIfPresent(Double.self, forKey: .ts)
    }

    var kingdom: Kingdom {
        var kingdom = Kingdom(boxes: b, supply: s, landscapes: land)
        kingdom.locked = locked
        kingdom.players = players ?? kingdom.players
        (kingdom.mode, kingdom.recommended, kingdom.start) = (mode, rec, start)
        (kingdom.bane, kingdom.army, kingdom.ferry, kingdom.mouse, kingdom.river) = (bane, army, ferry, mouse, river)
        (kingdom.ally, kingdom.prophecy, kingdom.obelisk) = (ally, proph, obel)
        (kingdom.boons, kingdom.traits, kingdom.colony, kingdom.shelters) = (boons ?? [], traits ?? [:], col, shel)
        return kingdom
    }
}

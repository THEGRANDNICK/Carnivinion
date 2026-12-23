import Foundation

/// A game's result like the web's `e.res`: who played, who won, the points, whether the crown was set by hand,
/// when it was entered (ms since 1970, the web's `t`) and by whom. Field names stay the web's for the sync.
struct GameResult: Codable, Equatable {
    var p: [String] = []
    var w: [String] = []
    var pts: [String: Double] = [:]
    var manual = false
    var t: Double = 0
    var by = ""

    init(p: [String] = [], w: [String] = [], pts: [String: Double] = [:], manual: Bool = false, t: Double = 0, by: String = "") {
        (self.p, self.w, self.pts, self.manual, self.t, self.by) = (p, w, pts, manual, t, by)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        p = try c.decodeIfPresent([String].self, forKey: .p) ?? []
        w = try c.decodeIfPresent([String].self, forKey: .w) ?? []
        pts = try c.decodeIfPresent([String: Double].self, forKey: .pts) ?? [:]
        manual = try c.decodeIfPresent(Bool.self, forKey: .manual) ?? false
        t = try c.decodeIfPresent(Double.self, forKey: .t) ?? 0
        by = try c.decodeIfPresent(String.self, forKey: .by) ?? ""
    }

    /// Who really played: with points entered, only those with points or a crown (web `playedIn`).
    var played: [String] { pts.isEmpty ? p : p.filter { pts[$0] != nil || w.contains($0) } }

    /// What still keeps the result from being saved, as a text key: two players and a winner among them are needed.
    var missing: String? {
        if p.count < 2 { return "needPlayers" }
        return w.contains(where: p.contains) ? nil : "needWinner"
    }

    /// The highest points win, ties crown everyone (web `autoCrown`); a crown set by hand stays.
    mutating func autoCrown() {
        guard !manual else { return }
        let scored = p.filter { pts[$0] != nil }
        guard let best = scored.compactMap({ pts[$0] }).max() else { return }
        w = scored.filter { pts[$0] == best }
    }
}

/// What the Podium needs of a played game.
struct PlayedGame {
    var result: GameResult
    /// When it was played: the result's time, else the draw's.
    var date: Date
    var boxes: [String]
    var mode: String?
}

/// Standings, titles and the "new leader" moment, as the web computes them (`podiumStats`, `achStats`).
enum Podium {
    /// Ranked from this many games on (web `MIN_GAMES`).
    static let minGames = 3
    /// Cushion of average wins in the performance score (web `PERF_K`).
    static let cushion = 2.0

    struct Standing: Equatable {
        var name: String
        var games = 0
        var wins = 0
        /// Wins shared among tied winners, and the wins one would expect (1/players per game).
        var actual = 0.0
        var expected = 0.0
        var best: Double?
        /// Performance: actual wins against expected ones, cushioned; 1 is average.
        var score: Double { (actual + Podium.cushion) / (expected + Podium.cushion) }
    }

    static func standings(_ games: [PlayedGame]) -> [Standing] {
        var table: [String: Standing] = [:]
        for game in games {
            let played = game.result.played
            let winners = game.result.w.filter(played.contains)
            for name in played {
                var s = table[name] ?? Standing(name: name)
                s.games += 1
                s.expected += 1 / Double(played.count)
                if winners.contains(name) {
                    s.wins += 1
                    s.actual += 1 / Double(winners.count)
                }
                if let points = game.result.pts[name], points > (s.best ?? -.infinity) { s.best = points }
                table[name] = s
            }
        }
        return table.values.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            if a.wins != b.wins { return a.wins > b.wins }
            if a.games != b.games { return a.games > b.games }
            return a.name.localizedCompare(b.name) == .orderedAscending
        }
    }

    /// The first of the ranked players, if anyone has played enough (web `leaderNow`).
    static func leader(_ games: [PlayedGame]) -> String? {
        standings(games).first { $0.games >= minGames }?.name
    }

    // MARK: seasons

    /// A quarter of a year: the podium ranks only its games, so old wins fade and everyone can catch up.
    struct Season: Hashable, Comparable {
        var year: Int
        var quarter: Int   // 1…4

        init(year: Int, quarter: Int) { (self.year, self.quarter) = (year, quarter) }

        init(_ date: Date, calendar: Calendar = .current) {
            let parts = calendar.dateComponents([.year, .month], from: date)
            self.init(year: parts.year ?? 0, quarter: ((parts.month ?? 1) - 1) / 3 + 1)
        }

        /// "Q1 2027".
        var label: String { "Q\(quarter) \(year)" }

        static func < (a: Season, b: Season) -> Bool { (a.year, a.quarter) < (b.year, b.quarter) }
    }

    /// The games of one season.
    static func games(_ games: [PlayedGame], in season: Season, calendar: Calendar = .current) -> [PlayedGame] {
        games.filter { Season($0.date, calendar: calendar) == season }
    }

    /// Every season before `now` with its ranked top three, newest first; a season nobody was ranked in is left out.
    static func pastSeasons(_ games: [PlayedGame], now: Season, calendar: Calendar = .current) -> [(season: Season, top: [Standing])] {
        let seasons = Set(games.map { Season($0.date, calendar: calendar) }).filter { $0 < now }.sorted(by: >)
        return seasons.compactMap { season in
            let top = Array(standings(Self.games(games, in: season, calendar: calendar)).filter { $0.games >= minGames }.prefix(3))
            return top.isEmpty ? nil : (season, top)
        }
    }

    // MARK: titles

    enum Tier: String { case bronze = "b", silver = "s", gold = "g" }

    struct Title {
        let id: String
        let tier: Tier
        /// Only the best player holds it at a time.
        let holder: Bool
        /// The number to reach, for the progress line.
        let target: Int?
    }

    /// The 20 titles in the web's order (web `ACH`).
    static let titles: [Title] = [
        .init(id: "first", tier: .bronze, holder: false, target: nil), .init(id: "diplomat", tier: .bronze, holder: false, target: nil),
        .init(id: "negative", tier: .bronze, holder: false, target: nil), .init(id: "longlose", tier: .bronze, holder: true, target: nil),
        .init(id: "curse", tier: .silver, holder: false, target: nil), .init(id: "battle", tier: .silver, holder: false, target: nil),
        .init(id: "close", tier: .silver, holder: false, target: nil), .init(id: "streak", tier: .silver, holder: false, target: 3),
        .init(id: "comeback", tier: .silver, holder: false, target: nil), .init(id: "nightowl", tier: .silver, holder: false, target: nil),
        .init(id: "bigtable", tier: .silver, holder: false, target: nil), .init(id: "regular", tier: .silver, holder: false, target: 20),
        .init(id: "landslide", tier: .gold, holder: false, target: nil), .init(id: "globetrotter", tier: .gold, holder: false, target: 10),
        .init(id: "collector", tier: .gold, holder: false, target: nil), .init(id: "unstoppable", tier: .gold, holder: false, target: 5),
        .init(id: "veteran", tier: .gold, holder: false, target: 50), .init(id: "legend", tier: .gold, holder: false, target: 100),
        .init(id: "points", tier: .gold, holder: true, target: nil), .init(id: "longwin", tier: .gold, holder: true, target: nil),
    ]

    static func title(_ id: String) -> Title? { titles.first { $0.id == id } }

    /// Everything about one player, in the order the games were played.
    struct Player {
        var name: String
        var earned: Set<String> = []
        var games = 0
        var wins = 0
        var run = 0
        var losingRun = 0
        var longestWinRun = 0
        var longestLosingRun = 0
        var wonBoxes: Set<String> = []
        var playedBoxes: Set<String> = []
        var best: Double?

        /// "2 of 3" toward a title with a target, or nil (web `achProgress`).
        func progress(_ id: String) -> (Int, Int)? {
            guard let target = Podium.title(id)?.target else { return nil }
            let value: Int? = switch id {
            case "streak", "unstoppable": longestWinRun
            case "regular", "veteran", "legend": games
            case "globetrotter": wonBoxes.count
            default: nil
            }
            return value.map { (min($0, target), target) }
        }
    }

    /// Titles per player (web `achStats`). `owned` are the owned boxes for "collector".
    static func players(_ games: [PlayedGame], owned: [String], calendar: Calendar = .current) -> [String: Player] {
        var all: [String: Player] = [:]
        for game in games.sorted(by: { $0.date < $1.date }) {
            let late = calendar.component(.hour, from: game.date) < 4
            for name in game.result.played {
                var player = all[name] ?? Player(name: name)
                player.record(game, late: late)
                all[name] = player
            }
        }
        let boxes = owned.filter { !["promo", "fan", "custom"].contains($0) && !$0.hasPrefix("own:") }   // the widget has no CardData
        for name in all.keys { all[name]?.finish(boxes: boxes) }
        // titles only the best can hold
        if let high = all.values.compactMap(\.best).max() {
            for (name, x) in all where x.best == high { all[name]?.earned.insert("points") }
        }
        func holders(_ value: (Player) -> Int, from minimum: Int, _ id: String) {
            let top = max(minimum, all.values.map(value).max() ?? 0)
            for (name, x) in all where value(x) >= top { all[name]?.earned.insert(id) }
        }
        holders(\.longestWinRun, from: 3, "longwin")
        holders(\.longestLosingRun, from: 4, "longlose")
        return all
    }

    /// Up to three titles shown next to a name: the ones picked in the profile, else the best ones (web `shownAch`).
    /// `picked` is nil when the player never chose; an empty choice made on purpose shows none.
    static func shown(_ earned: Set<String>, picked: [String]?) -> [String] {
        if let picked {
            let chosen = picked.filter(earned.contains)
            if !chosen.isEmpty || picked.isEmpty { return Array(chosen.prefix(3)) }
        }
        let order: [Tier: Int] = [.gold: 0, .silver: 1, .bronze: 2]
        return Array(titles.filter { earned.contains($0.id) }.enumerated()
            .sorted { (order[$0.element.tier]!, $0.offset) < (order[$1.element.tier]!, $1.offset) }
            .map(\.element.id).prefix(3))
    }

    // MARK: fame

    /// What was known last time: the leader and each player's titles (web `ST.fame`, v2).
    struct Fame: Codable, Equatable {
        var leader: String?
        var badges: [String: [String]] = [:]
        var v = 2
    }

    static func fame(_ games: [PlayedGame], owned: [String]) -> Fame {
        let titles = players(games, owned: owned).compactMapValues { $0.earned.isEmpty ? nil : $0.earned.sorted() }
        // the leader is the current season's, as the podium shows it; titles count every game
        return Fame(leader: leader(Self.games(games, in: Season(.now))), badges: titles)
    }

    /// What changed since `before`: a new leader (and who led before) and the titles gained, in a stable order.
    static func news(from before: Fame?, to now: Fame) -> (leader: (new: String, old: String?)?, gained: [(name: String, id: String)]) {
        guard let before, before.v == 2 else { return (nil, []) }
        var leader: (String, String?)?
        if let current = now.leader, current != before.leader { leader = (current, before.leader) }
        var gained: [(String, String)] = []
        for name in now.badges.keys.sorted() {
            for id in titles.map(\.id) where now.badges[name]!.contains(id) && !(before.badges[name] ?? []).contains(id) {
                gained.append((name, id))
            }
        }
        return (leader, gained)
    }
}

private extension Podium.Player {
    /// One game counted for this player, in date order.
    mutating func record(_ game: PlayedGame, late: Bool) {
        let played = game.result.played, winners = game.result.w.filter(played.contains), pts = game.result.pts
        games += 1
        playedBoxes.formUnion(game.boxes)
        if let points = pts[name] {
            best = max(best ?? points, points)
            if points < 0 { earned.insert("negative") }
        }
        if late { earned.insert("nightowl") }
        guard winners.contains(name) else {
            losingRun += 1
            run = 0
            longestLosingRun = max(longestLosingRun, losingRun)
            return
        }
        if losingRun >= 5 { earned.insert("comeback") }
        wins += 1
        run += 1
        losingRun = 0
        longestWinRun = max(longestWinRun, run)
        wonBoxes.formUnion(game.boxes)
        let lead = pts[name].flatMap { mine in played.filter { $0 != name }.compactMap { pts[$0] }.max().map { mine - $0 } }
        let won: [(String, Bool)] = [
            ("first", true), ("curse", game.mode == "cursed"), ("battle", game.mode == "attack"),
            ("diplomat", winners.count > 1), ("bigtable", played.count >= 5),
            ("close", lead == 1), ("landslide", (lead ?? 0) >= 30)
        ]
        earned.formUnion(won.filter(\.1).map(\.0))
    }

    /// The titles counted over all games.
    mutating func finish(boxes: [String]) {
        let reached: [(String, Bool)] = [
            ("streak", longestWinRun >= 3), ("unstoppable", longestWinRun >= 5),
            ("regular", games >= 20), ("veteran", games >= 50), ("legend", games >= 100),
            ("globetrotter", wonBoxes.count >= 10),
            ("collector", boxes.count > 1 && boxes.allSatisfy(playedBoxes.contains))
        ]
        earned.formUnion(reached.filter(\.1).map(\.0))
    }
}

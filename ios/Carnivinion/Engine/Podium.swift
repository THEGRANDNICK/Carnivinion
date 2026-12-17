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
            let played = game.result.played
            let winners = game.result.w.filter(played.contains)
            let pts = game.result.pts
            let hour = calendar.component(.hour, from: game.date)
            for name in played {
                var x = all[name] ?? Player(name: name)
                x.games += 1
                x.playedBoxes.formUnion(game.boxes)
                if let points = pts[name] {
                    if points > (x.best ?? -.infinity) { x.best = points }
                    if points < 0 { x.earned.insert("negative") }
                }
                if winners.contains(name) {
                    if x.losingRun >= 5 { x.earned.insert("comeback") }
                    x.wins += 1
                    x.run += 1
                    x.losingRun = 0
                    x.longestWinRun = max(x.longestWinRun, x.run)
                    x.earned.insert("first")
                    x.wonBoxes.formUnion(game.boxes)
                    if game.mode == "cursed" { x.earned.insert("curse") }
                    if game.mode == "attack" { x.earned.insert("battle") }
                    if winners.count > 1 { x.earned.insert("diplomat") }
                    if played.count >= 5 { x.earned.insert("bigtable") }
                    if let points = pts[name], let other = played.filter({ $0 != name }).compactMap({ pts[$0] }).max() {
                        if points - other == 1 { x.earned.insert("close") }
                        if points - other >= 30 { x.earned.insert("landslide") }
                    }
                } else {
                    x.losingRun += 1
                    x.run = 0
                    x.longestLosingRun = max(x.longestLosingRun, x.losingRun)
                }
                if hour < 4 { x.earned.insert("nightowl") }
                all[name] = x
            }
        }
        let boxes = owned.filter { $0 != "promo" && $0 != "custom" }
        for name in all.keys {
            var x = all[name]!
            if x.longestWinRun >= 3 { x.earned.insert("streak") }
            if x.longestWinRun >= 5 { x.earned.insert("unstoppable") }
            if x.games >= 20 { x.earned.insert("regular") }
            if x.games >= 50 { x.earned.insert("veteran") }
            if x.games >= 100 { x.earned.insert("legend") }
            if x.wonBoxes.count >= 10 { x.earned.insert("globetrotter") }
            if boxes.count > 1 && boxes.allSatisfy(x.playedBoxes.contains) { x.earned.insert("collector") }
            all[name] = x
        }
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
        return Fame(leader: leader(games), badges: titles)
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

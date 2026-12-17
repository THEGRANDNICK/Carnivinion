import Foundation
import Observation
import WidgetKit

enum AppTab: Hashable {
    case kingdom, podium, scan, settings
}

/// The app's state: card data, settings, seen rotation and history. Everything stays on the device.
@Observable
final class AppModel {
    let data: CardData
    var settings: Settings
    var seen: SeenRotation
    var history: [Game]
    var currentGameID: UUID?
    /// The name at the top was tapped: back to the wheel once the table is on screen.
    var goHome = false
    var tab = AppTab.kingdom
    /// One short line for the toast; cleared by the view after a few seconds.
    var toast: String?

    private let directory: URL

    init(data: CardData = .load(), directory: URL = AppModel.defaultDirectory) {
        self.data = data
        self.directory = directory
        settings = Self.read(Settings.self, from: directory.appendingPathComponent("settings.json")) ?? Settings()
        seen = Self.read(SeenRotation.self, from: directory.appendingPathComponent("seen.json")) ?? SeenRotation()
        let games = Self.read([Game].self, from: directory.appendingPathComponent("history.json")) ?? []
        history = games
        // the table shows this device's last kingdom, not a newer one a friend played
        currentGameID = (games.first { $0.syncID == nil } ?? games.first)?.id
        Lang.chosen = settings.language
        // the keychain outlives the app: a token left from an earlier install goes once its settings are gone
        if settings.syncRepo.isEmpty { FriendsSync.token = nil }
    }

    // MARK: drawing

    func engine() -> Randomizer<SystemRandomNumberGenerator> {
        Randomizer(data: data, settings: settings, seen: seen, rng: SystemRandomNumberGenerator())
    }

    var playableBoxes: [String] { engine().ownedBoxes() }
    var currentGame: Game? { history.first { $0.id == currentGameID } }

    /// Wheel, boxes and cards in one go (the web app's quick mode).
    func drawKingdom() {
        var engine = self.engine()
        let count = Int.random(in: engine.wheelRange())
        deal(boxes: engine.drawBoxes(count))
    }

    /// Deals the cards for the drawn boxes, keeping the locked cards of the current kingdom.
    /// With `picked` the cards chosen by hand are dealt (web "Selbst wählen"); the rest of the ten is filled at random.
    @discardableResult
    func deal(boxes: [String], picked: (supply: [String], landscapes: [String])? = nil) -> Bool {
        var engine = self.engine()
        let current = currentGame?.kingdom
        let keepSupply = picked?.supply ?? current?.locked.filter { current?.supply.contains($0) ?? false } ?? []
        let keepLand = picked?.landscapes ?? current?.locked.filter { current?.landscapes.contains($0) ?? false } ?? []
        do {
            let (kingdom, note) = try engine.deal(boxes: boxes, keepSupply: keepSupply, keepLandscapes: keepLand,
                                                  manual: picked != nil, exactLandscapes: picked != nil)
            seen = engine.seen
            let game = Game(kingdom: kingdom)
            history.insert(game, at: 0)
            trimHistory()
            currentGameID = game.id
            toast = note.map { text($0) }
            return true
        } catch let error as DealError {
            toast = text(error)
        } catch {
            toast = nil
        }
        return false
    }

    func replace(_ card: String, with chosen: String? = nil) {
        guard let game = currentGame else { return }
        var engine = self.engine()
        guard let kingdom = engine.replace(card, with: chosen, in: game.kingdom) else {
            toast = t("notEnough")
            return
        }
        seen = engine.seen
        update(game.id) { $0.kingdom = kingdom }
    }

    func toggleLock(_ card: String) {
        guard let game = currentGame else { return }
        update(game.id) { game in
            if game.kingdom.locked.contains(card) {
                game.kingdom.locked.removeAll { $0 == card }
            } else {
                game.kingdom.locked.append(card)
            }
        }
    }

    /// Blocks a card for all future draws, and replaces it if it is on the table.
    func toggleBlock(_ card: String) {
        if settings.blocked.contains(card) {
            settings.blocked.removeAll { $0 == card }
            return
        }
        settings.blocked.append(card)
        if let game = currentGame, engine().slot(of: card, in: game.kingdom) != nil { replace(card) }
    }

    func open(_ game: Game) {
        currentGameID = game.id
        openedGame = game.id
        tab = .kingdom
    }

    /// A game opened from elsewhere (history, a code, a scan); the Königreich tab shows its table once.
    var openedGame: UUID?

    /// A kingdom from a link, QR code or the table scan goes on the table like a drawn one (web `loadShared`, `playKingdom`).
    /// What it needs but does not say (a Bane, an Ally …) is filled in from the owned boxes.
    func play(_ shared: Kingdom, scanned: Bool = false) {
        var engine = self.engine()
        var kingdom = shared
        engine.resolve(&kingdom, pool: engine.pool(kingdom.boxes.isEmpty ? engine.ownedBoxes() : kingdom.boxes), fresh: false)
        if scanned {
            kingdom.players = settings.players
            engine.markSeen(kingdom.supply + kingdom.landscapes)
            seen = engine.seen
        } else if kingdom.players != settings.players {
            settings.players = kingdom.players
            toast = t("playersFrom", ["n": "\(kingdom.players)"])
        }
        let game = Game(kingdom: kingdom)
        history.insert(game, at: 0)
        trimHistory()
        open(game)
    }

    /// Games the Podium can sweep away: on the web the favourites are a list of their own and outlive
    /// both deletes, so here a favourite stays, and so does the kingdom on the table.
    /// Results come with the Podium (#7); until then no game has one.
    var gamesWithoutResult: [Game] { history.filter { $0.result == nil && !$0.favorite && $0.id != currentGameID } }

    /// "Spiele ohne Ergebnis löschen" (web `delnores`). Favourites and the kingdom on the table stay. Returns how many went.
    @discardableResult
    func deleteGamesWithoutResult() -> Int {
        let gone = Set(gamesWithoutResult.map(\.id))
        history.removeAll { gone.contains($0.id) }
        return gone.count
    }

    /// "Ganzen Verlauf löschen" (web `clearhist`): every game, results too, but favourites and the kingdom on the table stay.
    /// With the friends sync only this device forgets: the results stay in the shared file and are not loaded here again.
    func clearHistory() {
        if !settings.syncRepo.isEmpty { settings.sync.hideBefore = now }
        history.removeAll { !$0.favorite && $0.id != currentGameID }
    }

    /// One game out of the history; its result also leaves the friends' file (web `delgame`).
    func deleteGame(_ id: UUID) {
        tomb(id)
        history.removeAll { $0.id == id }
        syncLater()
    }

    // MARK: friends sync

    /// Raised to ask for a sync soon; the app waits a moment so several changes go in one write (web `syncLater`).
    var syncWanted = 0

    func syncLater() { if !settings.syncRepo.isEmpty { syncWanted += 1 } }

    /// Marks a result as deleted for the other devices (web `syncTomb`).
    private func tomb(_ id: UUID) {
        guard !settings.syncRepo.isEmpty, let game = history.first(where: { $0.id == id }), game.result != nil else { return }
        settings.sync.del[game.syncKey] = now
    }

    private var now: Double { (Date().timeIntervalSince1970 * 1000).rounded() }

    private func update(_ id: UUID, _ change: (inout Game) -> Void) {
        guard let index = history.firstIndex(where: { $0.id == id }) else { return }
        change(&history[index])
    }

    /// Like the web app: games with a result stay, of the others the newest 60.
    private func trimHistory() {
        var open = 0
        history = history.filter { game in
            if game.result != nil { return true }
            open += 1
            return open <= 60
        }
    }

    // MARK: results

    /// Counts time the kingdom is on screen at the table; after `playMin` minutes it counts as played (web, every 15 s).
    func tablePassed(seconds: Double) {
        guard let id = currentGameID, let game = currentGame, game.result == nil, game.started == nil else { return }
        let shown = (game.shownMs ?? 0) + seconds * 1000
        update(id) {
            $0.shownMs = shown
            if shown >= Double(settings.playMin) * 60_000 { $0.started = (Date().timeIntervalSince1970 * 1000).rounded() }
        }
    }

    /// "Who won the last game?" before a new round: the kingdom was played and has no result yet.
    var asksForResult: Bool { settings.askRes && currentGame.map { $0.result == nil && $0.started != nil } == true }

    var playedGames: [PlayedGame] { history.compactMap(\.played) }

    /// What the last result changed: a new leader and titles gained (web `celebrateChanges`); shown once, then cleared.
    var fameNews: (leader: (new: String, old: String?)?, gained: [(name: String, id: String)])?

    /// Stores a result like the web's `saveresult`: only who really played, the time, the names remembered.
    func saveResult(_ result: GameResult, for id: UUID) {
        var stored = result
        stored.w = result.w.filter(result.p.contains)
        stored.t = (Date().timeIntervalSince1970 * 1000).rounded()
        stored.p = stored.played
        update(id) { $0.result = stored }
        for name in result.p where !settings.people.contains(name) { settings.people.append(name) }
        settings.lastPlayers = result.p
        settings.players = max(2, min(6, result.p.count))
        celebrate()
        syncLater()
    }

    func removeResult(for id: UUID) {
        tomb(id)
        update(id) { $0.result = nil }
        settings.fame = Podium.fame(playedGames, owned: engine().ownedBoxes())
        syncLater()
    }

    var hasFameNews: Bool { fameNews != nil }

    /// Compares with what was known before and keeps the news for the fame sheet (also after a sync).
    func celebrate() {
        let now = Podium.fame(playedGames, owned: engine().ownedBoxes())
        let news = Podium.news(from: settings.fame, to: now)
        settings.fame = now
        if news.leader != nil || !news.gained.isEmpty { fameNews = news }
    }

    /// Renames a player in every result, or merges two (web `renamePlayer`).
    func renamePlayer(_ from: String, to: String) {
        let now = (Date().timeIntervalSince1970 * 1000).rounded()
        let swap = { (name: String) in name == from ? to : name }
        for index in history.indices {
            guard var result = history[index].result, result.p.contains(from) else { continue }
            result.p = unique(result.p.map(swap))
            result.w = unique(result.w.map(swap))
            result.pts = Dictionary(result.pts.map { (swap($0.key), $0.value) }, uniquingKeysWith: { a, _ in a })
            result.t = now
            history[index].result = result
        }
        if let profile = settings.profiles.removeValue(forKey: from) { settings.profiles[to] = Profile(show: profile.show, t: now) }
        settings.people = unique(settings.people.map(swap))
        settings.lastPlayers = unique(settings.lastPlayers.map(swap))
        syncLater()
    }

    /// Deletes the result of every game the player took part in; the kingdoms stay (web `delplayer`). Returns how many.
    @discardableResult
    func deletePlayer(_ name: String) -> Int {
        let ids = history.filter { $0.result?.played.contains(name) ?? false }.map(\.id)
        for id in ids {
            tomb(id)
            update(id) { $0.result = nil }
        }
        settings.people.removeAll { $0 == name }
        syncLater()
        return ids.count
    }

    /// Up to three titles shown on the podium (web `setShown`).
    func setShown(_ name: String, _ ids: [String]) {
        settings.profiles[name] = Profile(show: Array(ids.prefix(3)), t: now)
        syncLater()
    }

    private func unique(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    // MARK: words

    func setLanguage(_ code: String) {
        Lang.chosen = code
        settings.language = code
    }

    func cardName(_ key: String) -> String { data.cards[key].map { Lang.pick($0.n) } ?? key }
    func boxName(_ id: String) -> String { data.boxes.first { $0.id == id }.map { Lang.pick($0.n) } ?? id }
    func typeName(_ type: String) -> String { Lang.index == 0 ? type : data.types[type] ?? type }
    /// The box a card comes from, for its emblem.
    func boxOf(_ card: String) -> String? { data.boxes.first { $0.e.values.contains { $0.contains(card) } }?.id }

    func text(_ note: DealNote) -> String {
        switch note {
        case .unmetRules(let rules): return t("rulesUnmet") + " " + rules.map { t("r_" + $0) }.joined(separator: ", ")
        case .fewForMode(let count): return "\(count) " + t("themeFew")
        case .recommendedFromCollection: return t("officialFallback")
        }
    }

    func text(_ error: DealError) -> String {
        switch error {
        case .notEnough: return t("notEnough")
        case .notEnoughForMode: return t("notEnoughMode")
        case .noRecommended: return t("noOfficial")
        }
    }

    // MARK: storage

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    func save() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        try? encoder.encode(settings).write(to: directory.appendingPathComponent("settings.json"), options: .atomic)
        try? encoder.encode(seen).write(to: directory.appendingPathComponent("seen.json"), options: .atomic)
        try? encoder.encode(history).write(to: directory.appendingPathComponent("history.json"), options: .atomic)
        updateWidget()
    }

    @ObservationIgnored private var widgetShown: PodiumSnapshot?

    /// The home-screen widget shows the podium's top three; it is told only when they change.
    private func updateWidget() {
        let now = PodiumSnapshot(games: playedGames, title: t("podium"), empty: t("podiumEmpty"), winsWord: t("wins"))
        guard now != widgetShown, let url = PodiumSnapshot.url else { return }
        widgetShown = now
        guard (try? JSONEncoder().encode(now).write(to: url, options: .atomic)) != nil else { return }
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let json = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: json)
    }
}

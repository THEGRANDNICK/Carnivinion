import AppIntents
import Foundation
import Observation
import WidgetKit

enum AppTab: Hashable {
    case kingdom, podium, history, settings
}

/// The app's state: card data, settings, seen rotation and history. Everything stays on the device.
@Observable
final class AppModel {
    /// The app's one model, for Siri and Shortcuts (#26), which run outside the views.
    @MainActor static weak var live: AppModel?

    /// The card data with the players' own cards added (web `registerCustom`).
    private(set) var data: CardData { didSet { playableMemo = nil } }   // own cards change what can be played
    @ObservationIgnored private let baseData: CardData
    var settings: Settings {
        didSet { if settings.custom != oldValue.custom { data = baseData.adding(settings.custom, boxName: Self.customBoxName) } }
    }
    var seen: SeenRotation
    var history: [Game]
    var currentGameID: UUID?
    /// The name at the top was tapped: back to the wheel once the table is on screen.
    /// The "Go" in the tab bar was tapped: a new kingdom on the table, from wherever (DrawFlow.dealNow).
    var goDeal = false
    /// Siri asked: the next Go deals a kingdom, whatever step the round is at.
    var goSure = false
    /// The header's share stall on the Podium opens "Punktestand teilen" there.
    var sharingScores = false
    var tab = AppTab.kingdom
    /// The "Mehr" tab was tapped: the Kingdom opens its choice sheet for the step on screen.
    var moreRequested = false
    /// Scannen is open: from "Mehr", the Podium or Friends (#35, U14).
    var scanning = false
    /// A card the "Card" widget asked to open.
    var cardRequested: String?
    /// Where History was opened from (the Podium or the Kingdom's "More"): its ✕ goes back there.
    var historyBack = AppTab.podium
    /// One short line for the toast; cleared by the view after a few seconds.
    var toast: String?
    /// Goes up with every `warn`: the toast shakes (#161).
    private(set) var warnings = 0
    /// A toast for something that did not work.
    func warn(_ text: String) {
        toast = text
        warnings += 1
    }

    private let directory: URL

    init(data: CardData = .load(), directory: URL = AppModel.defaultDirectory) {
        baseData = data
        self.directory = directory
        let settings = Self.read(Settings.self, from: directory.appendingPathComponent("settings.json")) ?? Settings()
        self.settings = settings
        self.data = data.adding(settings.custom, boxName: Self.customBoxName)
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

    /// Worked out once per change of the settings: the table and Go ask for it on every redraw (#79).
    var playableBoxes: [String] {
        if let memo = playableMemo, memo.settings == settings { return memo.boxes }
        let boxes = engine().ownedBoxes()
        playableMemo = (settings, boxes)
        return boxes
    }
    @ObservationIgnored private var playableMemo: (settings: Settings, boxes: [String])?
    var currentGame: Game? { history.first { $0.id == currentGameID } }

    /// Deals the cards for the drawn boxes, keeping the locked cards of the current kingdom.
    /// `avoid`: the picked ten come from "Describe a game"; no extra pile is one of these, and the landscapes are drawn as always.
    /// With `picked` the cards chosen by hand are dealt (web "Selbst wählen"); the rest of the ten is filled at random.
    @discardableResult
    func deal(boxes: [String], picked: (supply: [String], landscapes: [String])? = nil, avoid: [String]? = nil) -> Bool {
        var engine = self.engine()
        if let avoid {   // the wish says what is dealt, not the game mode
            engine.settings.mode = "normal"
            engine.settings.blocked += avoid
        }
        let current = currentGame?.kingdom
        let keepSupply = picked?.supply ?? current?.locked.filter { current?.supply.contains($0) ?? false } ?? []
        let keepLand = picked?.landscapes ?? current?.locked.filter { current?.landscapes.contains($0) ?? false } ?? []
        do {
            let (kingdom, note) = try engine.deal(boxes: boxes, keepSupply: keepSupply, keepLandscapes: keepLand,
                                                  manual: picked != nil, exactLandscapes: picked != nil && avoid == nil)
            seen = engine.seen
            dropUnplayed()
            let game = Game(kingdom: kingdom)
            history.insert(game, at: 0)
            trimHistory()
            currentGameID = game.id
            toast = note.map { text($0) }
            return true
        } catch let error as DealError {
            warn(text(error))
        } catch {
            toast = nil
        }
        return false
    }

    /// The game whose result is being typed: a friend's new deal (#117) does not take it away.
    @ObservationIgnored var enteringResult: UUID?

    /// A re-deal replaces the kingdom on the table while nobody played it: no result, no favourite, not started,
    /// and dealt less than the play time ago (an older one may have been played away from the screen).
    func dropUnplayed() {
        if let old = currentGame, old.id != enteringResult, old.result == nil, !old.favorite, old.started == nil, old.syncID == nil,
           Date().timeIntervalSince(old.date) < Double(settings.playMin) * 60 {
            history.removeAll { $0.id == old.id }
        }
    }

    func replace(_ card: String, with chosen: String? = nil) {
        guard let game = currentGame else { return }
        var engine = self.engine()
        guard let kingdom = engine.replace(card, with: chosen, in: game.kingdom) else {
            warn(t("notEnough"))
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

    /// History is a page of its own, no longer a tab: opened from the Podium or "More", closed back to where it came from.
    func showHistory() {
        if tab != .history { historyBack = tab }
        tab = .history
    }

    func closeHistory() { tab = historyBack }

    func open(_ game: Game) {
        currentGameID = game.id
        openedGame = game.id
        tab = .kingdom
    }

    /// A game opened from elsewhere (history, a code, a scan); the Königreich tab shows its table once.
    var openedGame: UUID?

    /// A kingdom from a link, QR code or the table scan goes on the table like a drawn one (web `loadShared`, `playKingdom`).
    /// What it needs but does not say (a Bane, an Ally …) is filled in from the owned boxes.
    func play(_ shared: Kingdom, scanned: Bool = false, fromCode: Bool = true) {
        var engine = self.engine()
        var kingdom = shared
        kingdom.shared = fromCode && !scanned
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

    /// A kingdom from the live SharePlay table (#117), taken as it is so every phone shows the same: into its game `id`
    /// (a replaced card; this phone's locks stay), or as a new game on the table.
    func takeShared(_ shared: Kingdom, into id: UUID?) -> Game {
        var kingdom = shared
        // a game with a result keeps the cards it was played with
        if let id, let index = history.firstIndex(where: { $0.id == id && $0.result == nil }) {
            // own cards are not shared: the others cannot take them off this table
            let own = { (cards: [String]) in cards.filter { $0.hasPrefix("custom:") } }
            kingdom.supply += own(history[index].kingdom.supply)
            kingdom.landscapes += own(history[index].kingdom.landscapes)
            kingdom.locked = history[index].kingdom.locked.filter { (kingdom.supply + kingdom.landscapes).contains($0) }
            kingdom.shared = history[index].kingdom.shared
            history[index].kingdom = kingdom
            return history[index]
        }
        kingdom.shared = true
        settings.players = kingdom.players
        let game = Game(kingdom: kingdom)
        history.insert(game, at: 0)
        trimHistory()
        currentGameID = game.id
        return game
    }

    /// "Play this" on a rulebook kingdom (web `data-playoff`): on the table, its cards count as seen.
    func playRecommended(_ recommended: RecommendedKingdom) {
        var engine = self.engine()
        let kingdom = engine.kingdom(from: recommended, boxes: nil)
        engine.markSeen(kingdom.supply + kingdom.landscapes)
        seen = engine.seen
        play(kingdom, fromCode: false)
    }

    /// Today's recommended kingdom, the same for everyone and on the website (owner 2026-12-20); a new day the next one.
    func dailyKingdom(now: Date = Date()) -> RecommendedKingdom? {
        let list = data.official
        return DailyKingdom.index(day: DailyKingdom.dayKey(now), count: list.count).map { list[$0] }
    }

    // MARK: own cards

    /// Adds or changes an own card; the box it is put into counts as owned, one switched off stays off when its card
    /// is only edited (web `addCustom`).
    func saveCustom(_ card: CustomCard) {
        var before: String?
        if let index = settings.custom.firstIndex(where: { $0.id == card.id }) {
            before = settings.custom[index].boxID
            settings.custom[index] = card
        } else {
            settings.custom.append(card)
        }
        if before != card.boxID { settings.owned.insert(card.boxID) }
    }

    /// The box a typed name means: one there already, whatever its capitals, else a new one (web `namedBox`).
    func box(named name: String) -> String? {
        let same = { (other: String?) in other?.lowercased() == name.lowercased() }
        if Self.customBoxName.contains(where: same) { return nil }
        if same("fan") || data.boxes.first(where: { $0.id == "fan" })?.n.contains(where: same) ?? false { return "fan" }
        return settings.custom.first { same($0.b) }?.b ?? name
    }

    func deleteCustom(_ id: String) { settings.custom.removeAll { $0.id == id } }

    /// "My cards" in English and German, for the box of the own cards.
    private static var customBoxName: [String?] {
        ["en", "de"].map { code in
            Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:))?
                .localizedString(forKey: "customBox", value: nil, table: nil)
        }
    }

    /// A friend's results from a `#s=` code or file (web `mergeAny`): merged, with "3 games added · 2 already there".
    /// Nil if it is no results code.
    func mergeScores(_ code: String) -> ScoreShare.Unpacked? {
        guard let shared = ScoreShare.unpack(code.removingPercentEncoding ?? code, codes: ShareCode(data: data)) else { return nil }
        let (added, known) = ScoreShare.merge(shared, into: &history, people: &settings.people)
        // the friend's games are not news to celebrate at the next result here
        settings.fame = Podium.fame(playedGames, owned: engine().ownedBoxes())
        toast = "\(added) \(t("scoresMerged"))" + (known > 0 ? " · \(known) \(t("scoresKnown"))" : "")
        return shared
    }

    /// Keeps a kingdom by name in the favourites, without playing it (web `savefav`).
    func saveFavorite(_ kingdom: Kingdom, name: String) {
        settings.favorites.insert(Favorite(name: name.trimmingCharacters(in: .whitespaces), kingdom: kingdom), at: 0)
        toast = t("saved")
    }

    /// A favourite goes on the table as a new game (web `data-open` on a favourite).
    func open(_ favorite: Favorite) {
        let game = Game(kingdom: favorite.kingdom)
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

    // MARK: backup

    /// The json files of the backup .zip, as the website writes them (`exportPhotos`): own cards, and the games with a result.
    var backupFiles: [String: Data] {
        let encoder = JSONEncoder()
        return ["carnivinion-custom.json": (try? encoder.encode(settings.custom)) ?? Data("[]".utf8),
                "carnivinion-games.json": (try? encoder.encode(BackupGames(people: settings.people, history: history))) ?? Data("{}".utf8)]
    }

    /// Takes in a backup's json files like the web's import: own cards and games with the same id are replaced, the rest added.
    func restore(_ files: [String: Data]) {
        let decoder = JSONDecoder()
        if let json = files["carnivinion-custom.json"], let cards = try? decoder.decode([CustomCard].self, from: json) {
            cards.forEach(saveCustom)
        }
        if let json = files["carnivinion-games.json"], let games = try? decoder.decode(BackupGames.self, from: json) {
            games.merge(into: &history, people: &settings.people)
            settings.fame = Podium.fame(playedGames, owned: engine().ownedBoxes())
        }
    }

    /// The tour on the first start (web `tutSeen`), not for someone who played before the app had it; or asked for again.
    var showsTour: Bool { tourAgain || (!settings.tutSeen && history.isEmpty) }
    var tourAgain = false
    /// The splash has gone: the first-run tour waits for it instead of covering it (owner 2026-12-19).
    var splashDone = true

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
    /// A picture pack's name for the player: "seaside-2.zip" → "Seaside 2", "cornucopia_guilds.zip" → both boxes.
    func packName(_ file: String) -> String {
        let (base, part) = SyncCode.pack(file)
        let boxes = base == "cornucopia_guilds" ? ["cornucopia", "guilds"] : [base]
        let known = data.boxes.contains { $0.id == boxes[0] }
        let name = known ? boxes.map(boxName).joined(separator: " + ") : base == "common" ? t("packCommon") : base.capitalized
        return part.isEmpty ? name : name + " " + part
    }
    func typeName(_ type: String) -> String { Lang.index == 0 ? type : data.types[type] ?? type }
    /// The box a card comes from, for its emblem.
    func boxOf(_ card: String) -> String? { data.boxID(of: card) }   // the table built once (#79)

    func text(_ note: DealNote) -> String {
        switch note {
        case .unmetRules(let rules): return t("rulesUnmet") + " " + rules.map { t("r_" + $0) }.joined(separator: ", ")
        // says the kingdom still has 10: "8 matching cards" alone read as 8 cards dealt (owner 2026-12-19)
        case .fewForMode(let count): return t("themeFewN", ["n": "\(count)", "m": "\(max(0, 10 - count))"])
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
        let settings = settings, seen = seen, history = history, directory = directory
        writer.sync { Self.write(settings, seen, history, to: directory) }   // after any write still queued
        updateWidget()
    }

    /// For the views' change handlers: one save for a burst of changes (a deal changes history and seen), encoded
    /// and written off the main thread – hundreds of games took a noticeable moment on every change (#79).
    func saveSoon() {
        guard !saveQueued else { return }
        saveQueued = true
        Task { @MainActor in
            saveQueued = false
            let settings = settings, seen = seen, history = history, directory = directory
            writer.async { Self.write(settings, seen, history, to: directory) }
            updateWidget()
        }
    }

    @ObservationIgnored private var saveQueued = false
    @ObservationIgnored private let writer = DispatchQueue(label: "carnivinion.save", qos: .utility)

    private nonisolated static func write(_ settings: Settings, _ seen: SeenRotation, _ history: [Game], to directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        try? encoder.encode(settings).write(to: directory.appendingPathComponent("settings.json"), options: .atomic)
        try? encoder.encode(seen).write(to: directory.appendingPathComponent("seen.json"), options: .atomic)
        try? encoder.encode(history).write(to: directory.appendingPathComponent("history.json"), options: .atomic)
    }

    @ObservationIgnored private var widgetShown: PodiumSnapshot?
    @ObservationIgnored private var deckShown: CardWidgetDeck?
    @ObservationIgnored private var deckBuiltFor: DeckInputs?
    private struct DeckInputs: Equatable { let boxes: [String]; let language: Int; let custom: [CustomCard] }

    /// The "Card" widget's deck: the kingdom cards of every expansion, owned or not, in the app's language,
    /// so the widget can show all cards, only chosen expansions (e.g. Arcana) or one card.
    var widgetDeck: CardWidgetDeck {
        let keys = Set(data.boxes.flatMap { data.cardKeys(inBox: $0.id) })
        let cards = keys.compactMap { key -> CardWidgetDeck.Card? in
            guard let card = data.cards[key], card.k == "K" else { return nil }
            return .init(key: key, name: Lang.pick(card.n), names: card.n.compactMap { $0 }, cost: card.c ?? "",
                         potion: card.p ?? 0, debt: card.dc ?? 0, types: card.t.map(typeName).joined(separator: " – "),
                         box: data.boxID(of: key) ?? "", text: Lang.plain(Lang.pick(card.d)))
        }
        let shown = Set(cards.map(\.box))
        return CardWidgetDeck(cards: cards.sorted { $0.name < $1.name },
                              boxes: data.boxes.filter { shown.contains($0.id) }.map { .init(id: $0.id, name: Lang.pick($0.n)) })
    }

    var podiumSnapshot: PodiumSnapshot {
        PodiumSnapshot(games: playedGames, title: t("podium"), empty: t("podiumEmpty"), winsWord: t("wins"))
    }

    /// The home-screen widgets: the podium's top three and the Card widget's deck; each is told only when it changes.
    /// Also at start, so a fresh install fills them before anything was saved.
    func updateWidget() {
        let now = podiumSnapshot
        // the deck is hundreds of cards with their texts: built again only when the boxes, the language or own cards change (#79)
        let deckFor = DeckInputs(boxes: playableBoxes, language: Lang.index, custom: settings.custom)
        if deckFor != deckBuiltFor, let url = CardWidgetDeck.url {
            let deck = widgetDeck
            if deck == deckShown {
                deckBuiltFor = deckFor
            } else if (try? JSONEncoder().encode(deck).write(to: url, options: .atomic)) != nil {
                deckShown = deck
                deckBuiltFor = deckFor   // only once written: a failed write is tried again at the next save
                WidgetCenter.shared.reloadTimelines(ofKind: "card")
                CarnivinionShortcuts.updateAppShortcutParameters()   // Siri learns the card names
            }
        }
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

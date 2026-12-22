import SwiftUI

enum Appearance: String, Codable, CaseIterable {
    case auto, light, dark

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum CardSort: String, Codable, CaseIterable {
    case cost, name, box
}

/// Colony & Platinum / Shelters: by the drawn cards (like the rules say), always or never.
enum RuleChoice: String, Codable, CaseIterable {
    case rule, always, never
}

/// Stored as settings.json. Add fields, never rename or remove them; every field has a default,
/// so an older file still loads. Mirrors the web app's `ST.s`, `ST.owned`, `ST.promos`, `ST.blocked`.
struct Settings: Codable, Equatable {
    /// A new player owns the base game, so the wheel works at once (web `DEF.owned`).
    var owned: Set<String> = ["dominion"]
    var players = 3
    var minBoxes = 1
    var maxBoxes = 3
    var maxLandscapes = 2
    var appearance = Appearance.auto
    var sort = CardSort.cost
    /// Box id → editions owned ("1", "2"); a box missing here counts with all its editions.
    var editions: [String: Set<String>] = [:]
    /// Promo cards owned; empty means all promos when the promo box is owned.
    var promos: Set<String> = []
    var mode = "normal"
    var customTypes: [String] = []
    /// Kingdom rules that must hold: buy, village, trash, draw, spread.
    var rules: Set<String> = []
    var perBox = true
    var landscapeDeck = true
    var colony = RuleChoice.rule
    var shelters = RuleChoice.rule
    var noAttacks = false
    var reactionWithAttack = false
    var noRepeat = true
    var blocked: [String] = []
    /// The phone stays lit while the kingdom is on the table (web `ST.wake`).
    var keepAwake = true
    /// The kingdom as a list instead of the wooden table (web `ST.view`).
    var listView = false
    /// The card catalog as whole card pictures instead of a list (web `ST.cardPics`).
    var catalogPictures = false
    /// The Black Market pile deals its fifteen cards; off, the players use their own deck (`bmDeck`, picked or scanned).
    var bmDraw = true
    var bmDeck: [String] = []
    /// Wooden knocks, card flicks and the fanfare (web `ST.sound`).
    var sound = true
    /// The fair music and its volume, 0…1 (web `ST.music`, `ST.vol`).
    var music = false
    var volume = 0.65
    /// "de" or "en" picked in the app; empty follows the phone's language.
    var language = ""
    /// The friends sync repository "owner/name" (web `ST.sync.repo`); its token lives in the keychain.
    var syncRepo = ""
    /// Picture-pack files already loaded from the sync repository: path → git sha (web `ST.sync.assets`).
    var syncAssets: [String: String] = [:]
    /// The long side the pack's pictures were stored at (web `ST.picSide`): packs loaded smaller are offered again.
    var pictureSide = 0
    /// Everyone who ever played (web `ST.people`), and who played last (web `ST.lastPlayers`).
    var people: [String] = []
    var lastPlayers: [String] = []
    var profiles: [String: Profile] = [:]
    /// The leader and titles known last time, to celebrate what changed (web `ST.fame`).
    var fame: Podium.Fame?
    /// Ask for the winner before a new round when the last kingdom was played (web `ST.askRes`, `s.playMin`).
    var askRes = true
    var playMin = 3
    /// "New kingdom" dealt at once (web `ST.fast`); kept for old settings and backups, no longer used by the app.
    var fast = false
    /// The number of boxes from the drum instead of the wheel (web `ST.pickManual`, `ST.pickN`).
    var pickManual = false
    var pickN = 2
    /// A new round starts with the boxes to tap; the wheel is one button away (iOS only).
    var startPick = true
    /// The first-run tour was shown (web `ST.tutSeen`).
    var tutSeen = false
    /// The friends sync of results (web `ST.sync`); repository and token are kept apart.
    var sync = SyncState()
    /// Kingdoms kept by name, apart from the history (web `ST.favorites`).
    var favorites: [Favorite] = []
    /// The players' own cards (web `ST.custom`), dealt as the box "custom".
    var custom: [CustomCard] = []
    /// The kingdom of the day and the ones already shown (#88).
    var daily = DailyKingdom()

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        owned = try c.decodeIfPresent(Set<String>.self, forKey: .owned) ?? d.owned
        players = try c.decodeIfPresent(Int.self, forKey: .players) ?? d.players
        minBoxes = try c.decodeIfPresent(Int.self, forKey: .minBoxes) ?? d.minBoxes
        maxBoxes = try c.decodeIfPresent(Int.self, forKey: .maxBoxes) ?? d.maxBoxes
        maxLandscapes = try c.decodeIfPresent(Int.self, forKey: .maxLandscapes) ?? d.maxLandscapes
        appearance = try c.decodeIfPresent(Appearance.self, forKey: .appearance) ?? d.appearance
        sort = try c.decodeIfPresent(CardSort.self, forKey: .sort) ?? d.sort
        editions = try c.decodeIfPresent([String: Set<String>].self, forKey: .editions) ?? d.editions
        promos = try c.decodeIfPresent(Set<String>.self, forKey: .promos) ?? d.promos
        mode = try c.decodeIfPresent(String.self, forKey: .mode) ?? d.mode
        customTypes = try c.decodeIfPresent([String].self, forKey: .customTypes) ?? d.customTypes
        rules = try c.decodeIfPresent(Set<String>.self, forKey: .rules) ?? d.rules
        perBox = try c.decodeIfPresent(Bool.self, forKey: .perBox) ?? d.perBox
        landscapeDeck = try c.decodeIfPresent(Bool.self, forKey: .landscapeDeck) ?? d.landscapeDeck
        colony = try c.decodeIfPresent(RuleChoice.self, forKey: .colony) ?? d.colony
        shelters = try c.decodeIfPresent(RuleChoice.self, forKey: .shelters) ?? d.shelters
        noAttacks = try c.decodeIfPresent(Bool.self, forKey: .noAttacks) ?? d.noAttacks
        reactionWithAttack = try c.decodeIfPresent(Bool.self, forKey: .reactionWithAttack) ?? d.reactionWithAttack
        noRepeat = try c.decodeIfPresent(Bool.self, forKey: .noRepeat) ?? d.noRepeat
        blocked = try c.decodeIfPresent([String].self, forKey: .blocked) ?? d.blocked
        keepAwake = try c.decodeIfPresent(Bool.self, forKey: .keepAwake) ?? d.keepAwake
        listView = try c.decodeIfPresent(Bool.self, forKey: .listView) ?? d.listView
        catalogPictures = try c.decodeIfPresent(Bool.self, forKey: .catalogPictures) ?? d.catalogPictures
        bmDraw = try c.decodeIfPresent(Bool.self, forKey: .bmDraw) ?? d.bmDraw
        bmDeck = try c.decodeIfPresent([String].self, forKey: .bmDeck) ?? d.bmDeck
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? d.sound
        music = try c.decodeIfPresent(Bool.self, forKey: .music) ?? d.music
        volume = try c.decodeIfPresent(Double.self, forKey: .volume) ?? d.volume
        language = try c.decodeIfPresent(String.self, forKey: .language) ?? d.language
        syncRepo = try c.decodeIfPresent(String.self, forKey: .syncRepo) ?? d.syncRepo
        syncAssets = try c.decodeIfPresent([String: String].self, forKey: .syncAssets) ?? d.syncAssets
        pictureSide = try c.decodeIfPresent(Int.self, forKey: .pictureSide) ?? d.pictureSide
        people = try c.decodeIfPresent([String].self, forKey: .people) ?? d.people
        lastPlayers = try c.decodeIfPresent([String].self, forKey: .lastPlayers) ?? d.lastPlayers
        profiles = try c.decodeIfPresent([String: Profile].self, forKey: .profiles) ?? d.profiles
        fame = try c.decodeIfPresent(Podium.Fame.self, forKey: .fame) ?? d.fame
        askRes = try c.decodeIfPresent(Bool.self, forKey: .askRes) ?? d.askRes
        playMin = try c.decodeIfPresent(Int.self, forKey: .playMin) ?? d.playMin
        fast = try c.decodeIfPresent(Bool.self, forKey: .fast) ?? d.fast
        pickManual = try c.decodeIfPresent(Bool.self, forKey: .pickManual) ?? d.pickManual
        pickN = try c.decodeIfPresent(Int.self, forKey: .pickN) ?? d.pickN
        tutSeen = try c.decodeIfPresent(Bool.self, forKey: .tutSeen) ?? d.tutSeen
        startPick = try c.decodeIfPresent(Bool.self, forKey: .startPick) ?? d.startPick
        sync = try c.decodeIfPresent(SyncState.self, forKey: .sync) ?? d.sync
        favorites = try c.decodeIfPresent([Favorite].self, forKey: .favorites) ?? d.favorites
        custom = try c.decodeIfPresent([CustomCard].self, forKey: .custom) ?? d.custom
        daily = try c.decodeIfPresent(DailyKingdom.self, forKey: .daily) ?? d.daily
    }
}

extension Settings {
    /// The promos in play of `all`: none when the promo box is off, all when none is named (like the engine reads it).
    func chosenPromos(of all: [String]) -> Set<String> {
        guard owned.contains("promo") else { return [] }
        return promos.isEmpty ? Set(all) : promos.intersection(all)
    }

    /// Switches one promo; with the last one off the promo box goes too.
    mutating func setPromo(_ card: String, on: Bool, of all: [String]) {
        var chosen = chosenPromos(of: all)
        if on { chosen.insert(card) } else { chosen.remove(card) }
        if chosen.isEmpty { owned.remove("promo") } else { owned.insert("promo") }
        promos = chosen.isSuperset(of: all) ? [] : chosen
    }
}

/// When each card was last on the table (game number), so nothing repeats until every card had its turn.
/// Stored as seen.json. Mirrors the web app's `ST.seenAt` / `ST.seenGame`.
struct SeenRotation: Codable, Equatable {
    var lastGame: [String: Int] = [:]
    var game = 0
}

/// Stored in history.json, newest first.
struct Game: Codable, Equatable, Identifiable {
    var id = UUID()
    var date = Date()
    var kingdom: Kingdom
    var favorite = false
    /// Who played and who won (web `e.res`); nil until entered.
    var result: GameResult?
    /// Time on screen at the table, and when that made it count as played (web `e.shownMs`, `e.started`, ms).
    var shownMs: Double?
    var started: Double?
    /// The web's id of a game that came in through the friends sync.
    var syncID: String?

    /// The id in the shared results file: the web's `'h' + ms` when the game was drawn, or the id it came with.
    var syncKey: String { syncID ?? "h\(Int64((date.timeIntervalSince1970 * 1000).rounded()))" }

    /// The Podium's view of it, if it has a result: played when the result was entered, else when drawn.
    var played: PlayedGame? {
        result.map { PlayedGame(result: $0, date: $0.t > 0 ? Date(timeIntervalSince1970: $0.t / 1000) : date, boxes: kingdom.boxes,
                                mode: kingdom.mode) }
    }
}

/// A kingdom saved by name (web `ST.favorites` entry `{id, name, k}`).
struct Favorite: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var kingdom: Kingdom
}

/// The titles a player shows on the podium, chosen in the profile (web `ST.profiles[name]`).
struct Profile: Codable, Equatable {
    var show: [String] = []
    /// When it was chosen, ms since 1970 (web `t`).
    var t: Double = 0
}

import Foundation

/// A dealt kingdom. Mirrors the web app's kingdom object `k` (v2): `b`, `s`, `land`, `locked`, `mode`, `rec`,
/// `bane`, `army`, `ferry`, `mouse`, `river`, `ally`, `proph`, `obel`, `boons`, `traits`, `col`, `shel`, `start`.
struct Kingdom: Codable, Equatable {
    var boxes: [String]
    var supply: [String]
    var landscapes: [String]
    var locked: [String] = []
    var players = 3
    var mode: String?
    var recommended: String?
    /// Young Witch's Bane (cost 2–3).
    var bane: String?
    /// Approaching Army's extra Attack pile.
    var army: String?
    /// Ferryman's set-aside pile (cost 3–4).
    var ferry: String?
    /// Way of the Mouse's set-aside Action (cost 2–3).
    var mouse: String?
    /// Riverboat's set-aside Action (cost 5).
    var river: String?
    var ally: String?
    var prophecy: String?
    var obelisk: String?
    var boons: [String] = []
    /// Trait → the pile it sits on.
    var traits: [String: String] = [:]
    var colony = false
    var shelters = false
    /// "curse" (start with 3 Curses) or "silver" (an extra Silver).
    var start: String?
    /// Came from a link or QR code (web `k.shared`): the table says so.
    var shared = false

    init(boxes: [String], supply: [String], landscapes: [String]) {
        self.boxes = boxes
        self.supply = supply
        self.landscapes = landscapes
    }

    /// The kingdom piles on the table: the ten, the Bane and the Approaching Army pile.
    var piles: [String] { supply + [bane, army].compactMap { $0 } }

    /// Every card that is part of the game, set-aside cards included.
    var inGame: [String] { supply + [bane, ferry, mouse, river, army].compactMap { $0 } }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        boxes = try c.decode([String].self, forKey: .boxes)
        supply = try c.decode([String].self, forKey: .supply)
        landscapes = try c.decode([String].self, forKey: .landscapes)
        locked = try c.decodeIfPresent([String].self, forKey: .locked) ?? []
        players = try c.decodeIfPresent(Int.self, forKey: .players) ?? 3
        mode = try c.decodeIfPresent(String.self, forKey: .mode)
        recommended = try c.decodeIfPresent(String.self, forKey: .recommended)
        bane = try c.decodeIfPresent(String.self, forKey: .bane)
        army = try c.decodeIfPresent(String.self, forKey: .army)
        ferry = try c.decodeIfPresent(String.self, forKey: .ferry)
        mouse = try c.decodeIfPresent(String.self, forKey: .mouse)
        river = try c.decodeIfPresent(String.self, forKey: .river)
        ally = try c.decodeIfPresent(String.self, forKey: .ally)
        prophecy = try c.decodeIfPresent(String.self, forKey: .prophecy)
        obelisk = try c.decodeIfPresent(String.self, forKey: .obelisk)
        boons = try c.decodeIfPresent([String].self, forKey: .boons) ?? []
        traits = try c.decodeIfPresent([String: String].self, forKey: .traits) ?? [:]
        colony = try c.decodeIfPresent(Bool.self, forKey: .colony) ?? false
        shelters = try c.decodeIfPresent(Bool.self, forKey: .shelters) ?? false
        start = try c.decodeIfPresent(String.self, forKey: .start)
        shared = try c.decodeIfPresent(Bool.self, forKey: .shared) ?? false
    }
}

/// Where a card sits in a kingdom; decides which cards can replace it.
enum Slot: Hashable {
    case supply, landscape, bane, army, ferry, mouse, river, ally, prophecy, obelisk, boon

    /// Where a slot keeps its card in a kingdom: one card, or a list.
    static var single: [Slot: WritableKeyPath<Kingdom, String?>] {
        [.bane: \.bane, .army: \.army, .ferry: \.ferry, .mouse: \.mouse, .river: \.river,
         .ally: \.ally, .prophecy: \.prophecy, .obelisk: \.obelisk]
    }
    static var lists: [Slot: WritableKeyPath<Kingdom, [String]>] {
        [.supply: \.supply, .landscape: \.landscapes, .boon: \.boons]
    }
}

/// A game mode of the web app (`MODES`). Names and descriptions come from the strings `mode.<id>.n` / `.d`.
struct GameMode {
    let id: String
    var types: [String] = []
    var costMin: Int?
    var costMax: Int?
    var landscapes: Int?
    var landscapeDeck = true
    var noAttacks = false
    var start: String?
    var rules: Set<String> = []
    var colony = false
    var shelters = false

    /// In the order of the web app's settings.
    static let ids = ["normal", "attack", "victory", "treasure", "night", "reaction", "landscape", "cheap", "luxury",
                      "peace", "cursed", "silver", "colony", "shelter", "official", "chaos", "custom"]

    static func named(_ id: String, customTypes: [String]) -> GameMode {
        id == "custom" ? GameMode(id: id, types: customTypes) : presets[id] ?? GameMode(id: "normal")
    }

    private static let presets: [String: GameMode] = [
        "attack": GameMode(id: "attack", types: ["Attack"]),
        "victory": GameMode(id: "victory", types: ["Victory"]),
        "treasure": GameMode(id: "treasure", types: ["Treasure"]),
        "night": GameMode(id: "night", types: ["Night", "Duration"]),
        "reaction": GameMode(id: "reaction", types: ["Reaction", "Attack"]),
        "landscape": GameMode(id: "landscape", landscapes: 4, landscapeDeck: false),
        "cheap": GameMode(id: "cheap", costMax: 4),
        "luxury": GameMode(id: "luxury", costMin: 5),
        "peace": GameMode(id: "peace", noAttacks: true),
        "cursed": GameMode(id: "cursed", start: "curse", rules: ["trashCurse"]),
        "silver": GameMode(id: "silver", start: "silver"),
        "colony": GameMode(id: "colony", colony: true),
        "shelter": GameMode(id: "shelter", shelters: true),
        "official": GameMode(id: "official")
    ]
}

/// What a game mode needs that the collection lacks (web `modeNeed`).
enum ModeNeed: Equatable {
    case box(String), landscapes
}

extension Randomizer {
    func modeNeed(_ mode: String) -> ModeNeed? {
        let owned = Set(ownedBoxes())
        let nightCards = { ownedPool().kingdom.contains { has($0, "Night") || has($0, "Duration") } }
        switch mode {
        case "colony" where !owned.contains("prosperity"): return .box("prosperity")
        case "shelter" where !owned.contains("darkAges"): return .box("darkAges")
        case "landscape" where ownedPool().landscapes.isEmpty: return .landscapes
        case "night" where !owned.contains("nocturne") && !nightCards(): return .box("nocturne")
        default: return nil
        }
    }
}

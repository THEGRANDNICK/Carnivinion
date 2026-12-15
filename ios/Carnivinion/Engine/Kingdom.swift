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
    }
}

/// Where a card sits in a kingdom; decides which cards can replace it.
enum Slot: Equatable {
    case supply, landscape, bane, army, ferry, mouse, river, ally, prophecy, obelisk, boon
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
        switch id {
        case "attack": return GameMode(id: id, types: ["Attack"])
        case "victory": return GameMode(id: id, types: ["Victory"])
        case "treasure": return GameMode(id: id, types: ["Treasure"])
        case "night": return GameMode(id: id, types: ["Night", "Duration"])
        case "reaction": return GameMode(id: id, types: ["Reaction", "Attack"])
        case "landscape": return GameMode(id: id, landscapes: 4, landscapeDeck: false)
        case "cheap": return GameMode(id: id, costMax: 4)
        case "luxury": return GameMode(id: id, costMin: 5)
        case "peace": return GameMode(id: id, noAttacks: true)
        case "cursed": return GameMode(id: id, start: "curse", rules: ["trashCurse"])
        case "silver": return GameMode(id: id, start: "silver")
        case "colony": return GameMode(id: id, colony: true)
        case "shelter": return GameMode(id: id, shelters: true)
        case "official": return GameMode(id: id)
        case "custom": return GameMode(id: id, types: customTypes)
        default: return GameMode(id: "normal")
        }
    }
}

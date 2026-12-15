import Foundation

/// Card keys of a set of boxes, split by kind, without blocked cards.
struct Pool {
    var kingdom: [String] = []
    var landscapes: [String] = []
    var allies: [String] = []
    var prophecies: [String] = []
    var boons: [String] = []
}

enum DealError: Error, Equatable {
    case notEnough, notEnoughForMode, noRecommended
}

/// What the players should know about a deal (shown as a toast).
enum DealNote: Equatable {
    case unmetRules([String])
    case fewForMode(Int)
    case recommendedFromCollection
}

/// The web app's kingdom generation, ported 1:1 (`poolFor`, `drawSet`, `dealCards`, `resolve`, `candidatesFor`,
/// `replaceCard`, `dealOfficial`). Settings and the seen rotation are copied in and read back by the caller.
struct Randomizer<G: RandomNumberGenerator> {
    let data: CardData
    var settings: Settings
    var seen: SeenRotation
    var rng: G
    private let cardBox: [String: String]

    init(data: CardData, settings: Settings, seen: SeenRotation = SeenRotation(), rng: G) {
        self.data = data
        self.settings = settings
        self.seen = seen
        self.rng = rng
        var map: [String: String] = [:]
        for box in data.boxes {
            for key in box.e.keys.sorted() {
                for card in box.e[key] ?? [] where map[card] == nil { map[card] = box.id }
            }
        }
        cardBox = map
    }

    // MARK: card helpers

    func has(_ key: String, _ type: String) -> Bool { data.cards[key]?.t.contains(type) ?? false }
    func isKingdom(_ key: String) -> Bool { data.cards[key]?.k == "K" }
    func effectiveCost(_ key: String) -> Int { (data.cards[key]?.coins ?? 0) + (data.cards[key]?.dc ?? 0) }
    func box(of key: String) -> String? { cardBox[key] }

    /// Costs exactly one of `values` in coins, without debt or potion.
    func plainCost(_ key: String, _ values: [String]) -> Bool {
        guard let card = data.cards[key] else { return false }
        return card.dc == nil && card.p == nil && values.contains(card.c ?? "")
    }

    private func english(_ key: String) -> String { data.cards[key]?.d.first.flatMap { $0 } ?? "" }

    // MARK: collection

    /// The cards of a box the players own: the chosen editions; for promos the chosen promo cards.
    func boxCards(_ id: String) -> [String] {
        guard settings.owned.contains(id), let box = data.boxes.first(where: { $0.id == id }) else { return [] }
        if id == "promo" {
            let all = box.e["1"] ?? []
            return settings.promos.isEmpty ? all : all.filter { settings.promos.contains($0) }
        }
        let editions = settings.editions[id] ?? Set(box.e.keys)
        var seenKeys = Set<String>()
        return box.e.keys.sorted().filter { editions.contains($0) }.flatMap { box.e[$0] ?? [] }.filter { seenKeys.insert($0).inserted }
    }

    /// Owned boxes with at least one kingdom card, in the web app's box order.
    func ownedBoxes() -> [String] {
        data.boxes.map(\.id).filter { boxCards($0).contains(where: isKingdom) }
    }

    func pool(_ boxes: [String]) -> Pool {
        let blocked = Set(settings.blocked)
        var all: [String] = []
        var added = Set<String>()
        for id in boxes { for key in boxCards(id) where !blocked.contains(key) && added.insert(key).inserted { all.append(key) } }
        var kingdom = all.filter(isKingdom)
        if settings.noAttacks { kingdom = kingdom.filter { !has($0, "Attack") } }
        let kind = { (k: String) in all.filter { data.cards[$0]?.k == k } }
        return Pool(kingdom: kingdom, landscapes: kind("L"), allies: kind("A"), prophecies: kind("P"), boons: kind("B"))
    }

    func ownedPool() -> Pool { pool(ownedBoxes()) }

    /// The numbers the wheel can land on.
    func wheelRange() -> ClosedRange<Int> {
        let high = max(1, min(settings.maxBoxes, ownedBoxes().count))
        let low = max(1, min(settings.minBoxes, high))
        return low...high
    }

    mutating func drawBoxes(_ count: Int) -> [String] {
        Array(ownedBoxes().shuffled(using: &rng).prefix(count))
    }

    // MARK: seen rotation

    /// Cards never dealt come first, then those dealt longest ago; a small random spread keeps kingdoms varied.
    mutating func preferUnseen(_ cards: [String]) -> [String] {
        let shuffled = cards.shuffled(using: &rng)
        guard settings.noRepeat else { return shuffled }
        let keyed = shuffled.map { ($0, Double(seen.lastGame[$0] ?? -1_000_000_000) + Double.random(in: 0..<1.5, using: &rng)) }
        return keyed.sorted { $0.1 < $1.1 }.map(\.0)
    }

    mutating func markSeen(_ cards: [String]) {
        seen.game += 1
        for card in cards { seen.lastGame[card] = seen.game }
    }

    // MARK: rules

    func meets(_ rule: String, _ key: String) -> Bool {
        let text = english(key)
        let found = { (pattern: String, options: String.CompareOptions) in
            text.range(of: pattern, options: options.union(.regularExpression)) != nil
        }
        switch rule {
        case "buy": return found(#"\+\d+ Buys?\b"#, [])
        case "village": return found(#"\+[2-9] Actions"#, []) || found("Villagers?", [])
        case "trash": return found("trash[^.<]{0,60}hand", .caseInsensitive)
        case "trashCurse":
            return found("trash[^.<]{0,60}hand", .caseInsensitive)
                && !found("trash (?:a |an |up to \\d+ )?(?:Copper|Treasure)", .caseInsensitive)
        case "draw": return found(#"\+[2-9] Cards"#, [])
        default: return true
        }
    }

    /// The kingdom rules a selection breaks, in the web app's order.
    func unmetRules(_ selection: [String], extra: Set<String> = []) -> [String] {
        let wanted = settings.rules.union(extra)
        var bad = ["buy", "village", "trash", "trashCurse", "draw"].filter { rule in
            wanted.contains(rule) && !selection.contains { meets(rule, $0) }
        }
        if wanted.contains("spread") {
            let cards = selection.compactMap { data.cards[$0] }
            let low = cards.contains { $0.dc == nil && $0.p == nil && $0.coins <= 3 }
            let high = cards.contains { $0.coins >= 5 || $0.dc != nil }
            let counts = Dictionary(grouping: cards, by: \.costKey).values.map(\.count)
            if !low || !high || (counts.max() ?? 0) > 4 { bad.append("spread") }
        }
        return bad
    }

    // MARK: dealing

    mutating func drawSet(_ pool: Pool, boxes: [String], keep: [String]) -> [String] {
        var chosen = keep
        if settings.perBox && boxes.count <= 10 {
            for id in boxes where chosen.count < 10 {
                let cards = Set(boxCards(id))
                if chosen.contains(where: { cards.contains($0) }) { continue }
                if let own = preferUnseen(pool.kingdom.filter { cards.contains($0) && !chosen.contains($0) }).first { chosen.append(own) }
            }
        }
        for card in preferUnseen(pool.kingdom) where chosen.count < 10 && !chosen.contains(card) { chosen.append(card) }
        if settings.reactionWithAttack && chosen.contains(where: { has($0, "Attack") }) && !chosen.contains(where: { has($0, "Reaction") }),
           let reaction = preferUnseen(pool.kingdom.filter { has($0, "Reaction") && !chosen.contains($0) }).first,
           let index = chosen.firstIndex(where: { !has($0, "Attack") && !keep.contains($0) }) {
            chosen[index] = reaction
        }
        return chosen
    }

    mutating func mode() -> GameMode {
        var id = settings.mode
        if id == "chaos" {
            id = GameMode.ids.filter { !["normal", "chaos", "custom", "official"].contains($0) }.randomElement(using: &rng) ?? "normal"
        }
        return GameMode.named(id, customTypes: settings.customTypes)
    }

    /// Deals a kingdom from `boxes`, keeping the locked cards. `manual` and `exactLandscapes` serve the "choose myself" path.
    mutating func deal(boxes: [String], keepSupply: [String] = [], keepLandscapes: [String] = [],
                       manual: Bool = false, exactLandscapes: Bool = false) throws -> (Kingdom, DealNote?) {
        var pool = self.pool(boxes)
        var keepS = keepSupply.filter { data.cards[$0] != nil }
        let keepL = keepLandscapes.filter { data.cards[$0] != nil }
        if Set(pool.kingdom + keepS).count < 10 { throw DealError.notEnough }
        let mode = self.mode()
        if mode.id == "official" && !manual { return try dealRecommended(boxes) }
        if mode.noAttacks {
            pool.kingdom = pool.kingdom.filter { !has($0, "Attack") }
            keepS = keepS.filter { !has($0, "Attack") }
        }
        if Set(pool.kingdom + keepS).count < 10 { throw DealError.notEnoughForMode }
        var note: DealNote?
        if !mode.types.isEmpty || mode.costMin != nil || mode.costMax != nil {
            let fitting = pool.kingdom.filter { key in
                (mode.types.isEmpty || mode.types.contains { has(key, $0) })
                    && effectiveCost(key) >= (mode.costMin ?? Int.min) && effectiveCost(key) <= (mode.costMax ?? Int.max)
            }
            if fitting.count >= 10 {
                pool.kingdom = fitting
            } else {
                var merged = keepS
                for key in fitting where !merged.contains(key) { merged.append(key) }
                keepS = Array(merged.prefix(10))
                note = .fewForMode(fitting.count)
            }
        }
        var best: [String] = []
        var bestBad: [String] = []
        for attempt in 0..<400 {
            let selection = drawSet(pool, boxes: boxes, keep: keepS)
            let bad = unmetRules(selection, extra: mode.rules)
            if attempt == 0 || bad.count < bestBad.count { best = selection; bestBad = bad }
            if bad.isEmpty { break }
        }
        var landCount = exactLandscapes ? 0 : landscapeCount(pool, mode: mode)
        landCount = max(landCount, keepL.count)
        let land = keepL + preferUnseen(pool.landscapes.filter { !keepL.contains($0) }).prefix(landCount - keepL.count)
        var kingdom = Kingdom(boxes: boxes, supply: best, landscapes: Array(land))
        kingdom.players = settings.players
        kingdom.locked = manual ? [] : keepS.filter { keepSupply.contains($0) } + keepL
        kingdom.mode = mode.id == "normal" ? nil : mode.id
        resolve(&kingdom, pool: pool, fresh: true)
        if mode.colony { kingdom.colony = true }
        if mode.shelters { kingdom.shelters = true }
        kingdom.start = mode.start
        markSeen(kingdom.supply + kingdom.landscapes)
        if !bestBad.isEmpty { note = .unmetRules(bestBad) }
        return (kingdom, note)
    }

    /// How many landscapes: shuffled into the randomizer deck like in the box, or always the maximum.
    mutating func landscapeCount(_ pool: Pool, mode: GameMode) -> Int {
        let landMax = mode.landscapes ?? settings.maxLandscapes
        guard landMax > 0 && !pool.landscapes.isEmpty else { return 0 }
        guard mode.landscapeDeck && settings.landscapeDeck else { return min(landMax, pool.landscapes.count) }
        // count the landscapes turned up before the tenth kingdom card
        let unshuffled = Array(repeating: false, count: pool.kingdom.count) + Array(repeating: true, count: pool.landscapes.count)
        var landscapes = 0
        var kingdomCards = 0
        for isLandscape in unshuffled.shuffled(using: &rng) {
            if isLandscape { landscapes += 1 } else { kingdomCards += 1; if kingdomCards == 10 { break } }
        }
        return min(landscapes, landMax)
    }

    // MARK: recommended kingdoms

    func recommendedFits(_ kingdom: RecommendedKingdom, boxes: [String]) -> Bool {
        let blocked = Set(settings.blocked)
        let available = Set(boxes.flatMap(boxCards))
        let ok = { (key: String) in data.cards[key] != nil && available.contains(key) && !blocked.contains(key) }
        return kingdom.s.allSatisfy { ok($0) && !(settings.noAttacks && has($0, "Attack")) } && kingdom.l.allSatisfy(ok)
    }

    mutating func kingdom(from recommended: RecommendedKingdom, boxes: [String]?) -> Kingdom {
        var seenBoxes: [String] = []
        for key in recommended.s + recommended.l { if let id = box(of: key), !seenBoxes.contains(id) { seenBoxes.append(id) } }
        var kingdom = Kingdom(boxes: boxes ?? seenBoxes, supply: recommended.s, landscapes: recommended.l)
        kingdom.players = settings.players
        kingdom.mode = "official"
        kingdom.recommended = recommended.n
        kingdom.bane = recommended.bane
        kingdom.ferry = recommended.ferry
        kingdom.mouse = recommended.mouse
        kingdom.river = recommended.river
        kingdom.boons = recommended.boons
        kingdom.colony = recommended.colony
        kingdom.shelters = recommended.shelters
        if let bane = kingdom.bane { kingdom.supply.removeAll { $0 == bane } }
        resolve(&kingdom, pool: pool(kingdom.boxes), fresh: false)
        return kingdom
    }

    mutating func dealRecommended(_ boxes: [String]) throws -> (Kingdom, DealNote?) {
        var candidates = data.official.filter { recommendedFits($0, boxes: boxes) }
        var note: DealNote?
        if candidates.isEmpty {
            candidates = data.official.filter { recommendedFits($0, boxes: ownedBoxes()) }
            note = .recommendedFromCollection
        }
        guard !candidates.isEmpty else { throw DealError.noRecommended }
        // fewest cards already seen first, with some randomness
        let keyed = candidates.map { candidate in
            (candidate, Double(candidate.s.filter { seen.lastGame[$0] != nil }.count) + Double.random(in: -2...2, using: &rng))
        }
        let choice = keyed.min { $0.1 < $1.1 }!.0
        let kingdom = self.kingdom(from: choice, boxes: note == nil ? boxes : nil)
        markSeen(kingdom.supply + kingdom.landscapes)
        return (kingdom, note)
    }

    // MARK: extras (Bane, Ferryman, Allies, Prophecies, Traits, Colony, Shelters …)

    /// Fills or clears every extra the cards in play need. `fresh` also decides Colony/Platinum and Shelters.
    mutating func resolve(_ k: inout Kingdom, pool: Pool, fresh: Bool) {
        resolveOnce(&k, pool: pool, fresh: fresh)
        // a Bane or set-aside card can bring its own needs (a Liaison as Bane needs an Ally): repeat until stable
        for _ in 0..<3 {
            let before = [k.ally, k.prophecy, k.army, k.bane, k.ferry, k.mouse, k.river]
            resolveOnce(&k, pool: pool, fresh: false)
            if [k.ally, k.prophecy, k.army, k.bane, k.ferry, k.mouse, k.river] == before { break }
        }
    }

    private mutating func resolveOnce(_ k: inout Kingdom, pool: Pool, fresh: Bool) {
        let all = ownedPool()
        if k.inGame.contains(where: { has($0, "Liaison") }) {
            if k.ally == nil { k.ally = all.allies.randomElement(using: &rng) }
        } else { k.ally = nil }
        if k.inGame.contains(where: { has($0, "Omen") }) {
            if k.prophecy == nil { k.prophecy = all.prophecies.randomElement(using: &rng) }
        } else { k.prophecy = nil }
        if k.prophecy == "Approaching Army" {
            if k.army == nil || k.supply.contains(k.army ?? "") {
                k.army = prefer(pool, unusedNow(k, all).filter { has($0, "Attack") })
            }
        } else { k.army = nil }
        if k.supply.contains("Young Witch") {
            if k.bane.map({ k.supply.contains($0) || $0 == k.army || !plainCost($0, ["2", "3"]) }) ?? true {
                k.bane = prefer(pool, unusedNow(k, all).filter { plainCost($0, ["2", "3"]) })
            }
        } else { k.bane = nil }
        if k.supply.contains("Ferryman") {
            if k.ferry.map({ k.piles.contains($0) }) ?? true {
                k.ferry = prefer(pool, unusedNow(k, all).filter { plainCost($0, ["3", "4"]) })
            }
        } else { k.ferry = nil }
        if k.landscapes.contains("Way of the Mouse") {
            if k.mouse.map({ k.piles.contains($0) }) ?? true {
                k.mouse = prefer(pool, unusedNow(k, all).filter { has($0, "Action") && plainCost($0, ["2", "3"]) })
            }
        } else { k.mouse = nil }
        if k.supply.contains("Riverboat") {
            if k.river.map({ k.piles.contains($0) }) ?? true {
                k.river = prefer(pool, unusedNow(k, all).filter { has($0, "Action") && !has($0, "Duration") && plainCost($0, ["5"]) })
            }
        } else { k.river = nil }
        if k.supply.contains("Druid") {
            if k.boons.count != 3 { k.boons = Array(all.boons.shuffled(using: &rng).prefix(3)) }
        } else { k.boons = [] }
        if k.landscapes.contains("Obelisk") {
            let actions = k.piles.filter { has($0, "Action") }
            if !actions.contains(k.obelisk ?? "") { k.obelisk = actions.randomElement(using: &rng) }
        } else { k.obelisk = nil }
        var traits: [String: String] = [:]
        var used = Set<String>()
        for trait in k.landscapes where has(trait, "Trait") {
            let candidates = k.piles.filter { (has($0, "Action") || has($0, "Treasure")) && !used.contains($0) }
            var pile = k.traits[trait]
            if pile == nil || !candidates.contains(pile ?? "") { pile = candidates.randomElement(using: &rng) }
            if let pile {
                traits[trait] = pile
                used.insert(pile)
            }
        }
        k.traits = traits
        if fresh {
            k.colony = decide(settings.colony, box: "prosperity", in: k)
            k.shelters = decide(settings.shelters, box: "darkAges", in: k)
        }
    }

    private func unusedNow(_ k: Kingdom, _ all: Pool) -> [String] {
        all.kingdom.filter { !k.piles.contains($0) && ![k.ferry, k.mouse, k.river].contains($0) }
    }

    /// The best unseen card, from the drawn boxes if possible.
    private mutating func prefer(_ pool: Pool, _ cards: [String]) -> String? {
        preferUnseen(cards.filter { pool.kingdom.contains($0) }).first ?? preferUnseen(cards).first
    }

    /// Colony / Shelters: by rule a random kingdom card decides (its box), or always / never.
    private mutating func decide(_ choice: RuleChoice, box id: String, in k: Kingdom) -> Bool {
        switch choice {
        case .always: return true
        case .never: return false
        case .rule:
            guard let card = k.supply.randomElement(using: &rng) else { return false }
            return box(of: card) == id
        }
    }

}

// MARK: replace and block

extension Randomizer {

    func slot(of key: String, in k: Kingdom) -> Slot? {
        if k.supply.contains(key) { return .supply }
        if k.landscapes.contains(key) { return .landscape }
        let singles: [(String?, Slot)] = [(k.bane, .bane), (k.army, .army), (k.ferry, .ferry), (k.mouse, .mouse), (k.river, .river),
                                          (k.ally, .ally), (k.prophecy, .prophecy), (k.obelisk, .obelisk)]
        if let match = singles.first(where: { $0.0 == key }) { return match.1 }
        return k.boons.contains(key) ? .boon : nil
    }

    func candidates(for slot: Slot, in k: Kingdom) -> [String] {
        let all = ownedPool()
        let notIn = { (x: String) in !k.piles.contains(x) && ![k.ferry, k.mouse, k.river].contains(x) }
        switch slot {
        case .supply:
            let mode = GameMode.named(k.mode ?? "normal", customTypes: settings.customTypes)
            let base = all.kingdom.filter { notIn($0) && !(mode.noAttacks && has($0, "Attack")) }
            let typed = mode.types.isEmpty ? base : base.filter { key in mode.types.contains { has(key, $0) } }
            let costed = typed.filter { effectiveCost($0) >= (mode.costMin ?? Int.min) && effectiveCost($0) <= (mode.costMax ?? Int.max) }
            return !costed.isEmpty ? costed : !typed.isEmpty ? typed : base
        case .bane: return all.kingdom.filter { notIn($0) && plainCost($0, ["2", "3"]) }
        case .army: return all.kingdom.filter { notIn($0) && has($0, "Attack") }
        case .ferry: return all.kingdom.filter { notIn($0) && plainCost($0, ["3", "4"]) }
        case .mouse: return all.kingdom.filter { notIn($0) && has($0, "Action") && plainCost($0, ["2", "3"]) }
        case .river: return all.kingdom.filter { notIn($0) && has($0, "Action") && !has($0, "Duration") && plainCost($0, ["5"]) }
        case .landscape: return all.landscapes.filter { !k.landscapes.contains($0) }
        case .ally: return all.allies.filter { $0 != k.ally }
        case .prophecy: return all.prophecies.filter { $0 != k.prophecy }
        case .obelisk: return k.piles.filter { has($0, "Action") && $0 != k.obelisk }
        case .boon: return all.boons.filter { !k.boons.contains($0) }
        }
    }

    /// Replaces a card, with a chosen one or the best unseen one from the drawn boxes. Nil when nothing fits.
    mutating func replace(_ key: String, with chosen: String? = nil, in k: Kingdom) -> Kingdom? {
        guard let slot = self.slot(of: key, in: k) else { return nil }
        let options = candidates(for: slot, in: k)
        let pool = self.pool(k.boxes)
        let inRound = options.filter { pool.kingdom.contains($0) || pool.landscapes.contains($0) }
        guard let new = chosen ?? preferUnseen(inRound.isEmpty ? options : inRound).first else { return nil }
        var k = k
        k.locked.removeAll { $0 == key }
        switch slot {
        case .supply: k.supply[k.supply.firstIndex(of: key)!] = new
        case .landscape: k.landscapes[k.landscapes.firstIndex(of: key)!] = new
        case .boon: k.boons[k.boons.firstIndex(of: key)!] = new
        case .bane: k.bane = new
        case .army: k.army = new
        case .ferry: k.ferry = new
        case .mouse: k.mouse = new
        case .river: k.river = new
        case .ally: k.ally = new
        case .prophecy: k.prophecy = new
        case .obelisk: k.obelisk = new
        }
        resolve(&k, pool: pool, fresh: false)
        markSeen([new])
        return k
    }
}

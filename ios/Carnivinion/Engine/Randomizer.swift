import Foundation

/// Draws a kingdom like the web app's basic path: how many boxes, which boxes, then the cards.
/// Game modes, kingdom rules and the no-repeat rotation follow in milestone 2.
struct Randomizer {
    let data: CardData

    /// Card keys of the given kind ("K" kingdom, "L" landscape) in the given boxes, sorted for stable results.
    func pool(boxes: [String], kind: String) -> [String] {
        boxes.reduce(into: Set<String>()) { $0.formUnion(data.cardKeys(inBox: $1)) }
            .filter { data.cards[$0]?.k == kind }
            .sorted()
    }

    /// Owned boxes that have kingdom cards, in the order of the web app.
    func playableBoxes(owned: Set<String>) -> [String] {
        data.boxes.map(\.id).filter { owned.contains($0) && !pool(boxes: [$0], kind: "K").isEmpty }
    }

    /// The numbers the wheel can land on.
    func boxCountRange(ownedCount: Int, min: Int, max: Int) -> ClosedRange<Int> {
        let high = Swift.max(1, Swift.min(max, ownedCount))
        let low = Swift.max(1, Swift.min(min, high))
        return low...high
    }

    func draw<G: RandomNumberGenerator>(settings: Settings, using rng: inout G) -> Kingdom? {
        let owned = playableBoxes(owned: settings.owned)
        guard !owned.isEmpty else { return nil }
        let count = Int.random(in: boxCountRange(ownedCount: owned.count, min: settings.minBoxes, max: settings.maxBoxes), using: &rng)
        let boxes = Array(owned.shuffled(using: &rng).prefix(count))
        return deal(boxes: boxes, owned: owned, maxLandscapes: settings.maxLandscapes, using: &rng)
    }

    /// Every drawn box gives at least one card; the rest comes from the drawn boxes,
    /// and only if they run short from the other owned boxes.
    func deal<G: RandomNumberGenerator>(boxes: [String], owned: [String], maxLandscapes: Int, using rng: inout G) -> Kingdom {
        var supply: [String] = []
        for box in boxes where supply.count < 10 {
            if let card = pool(boxes: [box], kind: "K").filter({ !supply.contains($0) }).randomElement(using: &rng) {
                supply.append(card)
            }
        }
        for source in [boxes, owned] {
            for card in pool(boxes: source, kind: "K").shuffled(using: &rng) where supply.count < 10 && !supply.contains(card) {
                supply.append(card)
            }
        }
        let landscapes = Array(pool(boxes: boxes, kind: "L").shuffled(using: &rng).prefix(Swift.max(0, maxLandscapes)))
        return Kingdom(boxes: boxes, supply: supply, landscapes: landscapes)
    }
}

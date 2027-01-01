import Observation
import SwiftUI
import UIKit

/// The Königreich tab's three steps like the web app: wheel (how many boxes) → box toss (which) → cards on the table.
/// Holds the moments' timing; the drawing itself is the engine's, through `AppModel`.
@MainActor
@Observable
final class DrawFlow {
    enum Stage: Int, CaseIterable {
        case wheel, boxes, kingdom
    }

    private let model: AppModel
    var stage: Stage
    /// The wheel's angle in degrees; animated by the view.
    var rotation = 0.0
    var count: Int?
    var boxes: [String]?
    /// The box the toss lights right now, and the ones already hit.
    var lit: String?
    var hit: [String] = []
    var busy = false
    /// Kept in the settings, so the choice outlives the app (web `ST.pickManual`, `ST.pickN`).
    var pickCount: Bool {
        get { model.settings.pickManual }
        set { model.settings.pickManual = newValue }
    }
    var pickedCount: Int {
        get { model.settings.pickN }
        set { model.settings.pickN = newValue }
    }
    /// Changes when a moment ends with a win: confetti and haptics follow it.
    var celebration = 0
    /// When the kingdom on the table was dealt here: its piles land one after another (#159).
    private(set) var dealtAt = Date.distantPast
    /// Kept here, not in the table: a table opened again a moment after a deal does not land once more.
    @ObservationIgnored let landing = DealtIn.Landing()

    /// A moment ended and the next step follows by itself in a moment; the action bar offers "Next" meanwhile.
    var pending = false

    /// "Selbst wählen" (web `flow.manual`): the boxes are tapped instead of drawn, then the cards are dealt or picked by hand.
    var manual = false
    /// The third step shows the card picker instead of the table (web stage `pick`).
    var picking = false
    var picks: [String] = []
    var pickedLandscapes: [String] = []
    /// A slide over the card picker under way; nil otherwise.
    private(set) var sliding: PickSlide?
    /// Boxes held down in the roof: they stay there crossed out and are left out of every Go until held again (owner 2026-12-20).
    var lockedBoxes: Set<String> = []
    /// Boxes held again since: they stay in the roof and are back in the next Go, though the kingdom has no card of theirs.
    var unlockedBoxes: Set<String> = []

    @ObservationIgnored private var skip = false
    /// A kingdom was opened while the wheel or the toss ran: it is shown at its end, and nothing is dealt over it.
    @ObservationIgnored private var showNext = false
    @ObservationIgnored private var next: Task<Void, Never>? {
        didSet { oldValue?.cancel() }
    }

    init(model: AppModel) {
        self.model = model
        stage = model.currentGame == nil ? .wheel : .kingdom
        if let kingdom = model.currentGame?.kingdom {
            count = kingdom.boxes.count
            boxes = kingdom.boxes
        } else {
            startManual()
        }
    }

    private var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    // MARK: steps

    /// "Random": from the boxes tapped by hand to the wheel, for a fresh draw.
    func toWheel() {
        guard !busy else { return }
        next = nil
        pending = false
        manual = false
        picking = false
        count = nil
        boxes = nil
        hit = []
        stage = .wheel
    }

    /// "Who won?" comes first before the next round or Go: the game on the table was played and has no result,
    /// whatever step is on screen (only the card picker deals without asking).
    /// Not in the card picker, and not on the box grid: Go there deals at once (owner 2026-12-19).
    var asksForResult: Bool { model.asksForResult && !picking && !onGrid }

    /// The Black Market deck of the game on the table, kept until it is drawn anew or another kingdom is on the table.
    /// Not stored: a restart draws a new one.
    @ObservationIgnored private var blackMarket: (cards: [String], game: UUID, deck: [String])?

    func blackMarketDeck(redraw: Bool = false) -> [String] {
        guard let game = model.currentGame else { return [] }
        if !redraw, let kept = blackMarket, kept.game == game.id, kept.cards == game.kingdom.inGame { return kept.deck }
        var engine = model.engine()
        let deck = engine.byCost(engine.blackMarketDeck(for: game.kingdom), name: model.cardName)
        blackMarket = (game.kingdom.inGame, game.id, deck)
        return deck
    }

    /// Shows the table of the game opened from elsewhere, whatever step was on screen.
    func showCurrent() {
        guard let kingdom = model.currentGame?.kingdom else { return }
        if busy {
            showNext = true
            skip = true
            return
        }
        next = nil
        pending = false
        manual = false
        picking = false
        count = kingdom.boxes.count
        boxes = kingdom.boxes
        stage = .kingdom
    }

    func toggleLock(_ box: String) {
        if lockedBoxes.remove(box) == nil {
            guard model.playableBoxes.count > 1 else { return }   // the only box: Go would deal it anyway
            lockedBoxes.insert(box)
            unlockedBoxes.remove(box)
        } else {
            unlockedBoxes.insert(box)
        }
    }

    /// A new round starts on the boxes to tap; the wheel is one tap away ("Random").
    func newRound() { startManual() }

    func skipMoment() { skip = true }

    // MARK: wheel

    var segments: [Int] { Wheel.segments(Array(model.engine().wheelRange())) }

    /// Spins to a random segment like the web: five turns plus the way to it, a little off-centre, easing out.
    /// With Reduce Motion the wheel only turns to its segment, without spinning.
    func spin() async {
        guard !busy else { return }
        next = nil
        pending = false
        let values = segments
        guard !values.isEmpty else { return }
        if Set(values).count == 1 {
            count = values[0]
            await toBoxes()
            return
        }
        let angle = 360 / Double(values.count)
        let index = Int.random(in: 0..<values.count)
        let centre = (Double(index) + 0.5) * angle
        let base = ((-centre - rotation).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let target = rotation + (reduceMotion ? 0 : 360 * 5) + base + Double.random(in: -0.35...0.35) * angle
        busy = true
        skip = false
        count = nil
        let start = rotation
        if reduceMotion {
            rotation = target
        } else {
            withAnimation(.timingCurve(0.2, 0.9, 0.3, 1, duration: 4.8)) { rotation = target }
            await tick(from: start, to: target, segment: angle, duration: 4.8)
        }
        if skip { withTransaction(Transaction(animation: nil)) { rotation = target } }
        busy = false
        count = values[index]
        AccessibilityNotification.Announcement("\(values[index]) " + t(values[index] == 1 ? "oneBox" : "nBoxes")).post()
        celebration += 1
        FairAudio.shared.fanfare()
        advance(after: skip ? 0.5 : 1.3) { await self.toBoxes() }
    }

    /// The number picked by hand instead of the wheel.
    func usePickedCount() async {
        count = min(max(1, pickedCount), model.playableBoxes.count)
        await toBoxes()
    }

    private func toBoxes() async {
        stage = .boxes
        await tossBoxes()
    }

    // MARK: box toss

    /// Lights random boxes faster and slower until each drawn box is hit, like the web's can toss.
    func tossBoxes() async {
        guard !busy, let count else { return }
        next = nil
        pending = false
        var engine = model.engine()
        let result = engine.drawBoxes(count)
        let owned = model.playableBoxes
        busy = true
        skip = false
        boxes = nil
        hit = []
        for target in result {
            if !reduceMotion {
                var delay = hit.isEmpty ? 0.055 : 0.07
                let growth = hit.isEmpty ? 1.13 : 1.22
                let free = owned.filter { !hit.contains($0) }
                while delay < 0.3 && !skip {
                    lit = free.filter { $0 != lit }.randomElement() ?? free.first
                    FairAudio.shared.beep(Double.random(in: 900...1400), length: 0.025, volume: 0.04)
                    await wait(delay)
                    delay *= growth
                }
                lit = nil
            }
            withAnimation(.spring(duration: 0.4, bounce: 0.3)) { hit.append(target) }
            FairAudio.shared.beep(1320, length: 0.12, volume: 0.07, wave: .triangle)
            if !reduceMotion && !skip { await wait(0.26) }
        }
        busy = false
        boxes = result
        AccessibilityNotification.Announcement(result.map(model.boxName).joined(separator: ", ")).post()
        celebration += 1
        FairAudio.shared.fanfare()
        advance(after: skip ? 0.5 : 1.3) { self.dealCards() }
    }

    // MARK: cards

    func dealCards() {
        guard let boxes else { return }
        next = nil
        pending = false
        if model.deal(boxes: boxes) {
            unlockedBoxes = []   // after the wheel's own draw too
            picking = false
            stage = .kingdom
            dealt()
        }
    }

    private func dealt() {
        dealtAt = .now
        celebration += 1
        FairAudio.shared.fanfare()
    }

    // MARK: choose myself

    /// Starts the hand-picked way: tap the boxes, then deal or pick the cards (web `manual`).
    /// The last kingdom's boxes are already tapped, so "Go!" deals from them at once.
    func startManual() {
        guard !busy else { return }
        next = nil
        pending = false
        manual = true
        picking = false
        count = nil
        let owned = model.playableBoxes
        let last = model.currentGame ?? model.history.first { $0.syncID == nil }   // not a friend's game
        // one box owned: it is ticked already, so Go deals at once
        let lastBoxes = last?.kingdom.boxes ?? []
        let hand = lastBoxes + unlockedBoxes.sorted().filter { !lastBoxes.contains($0) }
        boxes = owned.count == 1 ? owned : hand.filter { owned.contains($0) && !lockedBoxes.contains($0) }
        hit = boxes ?? []
        picks = []
        pickedLandscapes = []
        stage = .boxes
    }

    /// The big "Go" in the tab bar: new cards from the boxes on the grid, else from the last kingdom's boxes;
    /// in the card picker it deals the picked cards and the rest at random, like "Fill the rest".
    func dealNow() {
        guard !busy else {   // a moment is running: Go hurries it on, and deals nothing extra
            skipMoment()
            return
        }
        if picking {
            finishPick(fill: true)
            return
        }
        // the step on screen goes on, as its own button did before (owner 2026-12-19: Go and "Spin!" were the same)
        if pending { advanceNow(); return }
        if stage == .wheel {
            if pickCount { Task { await usePickedCount() } } else if count != nil { advanceNow() } else { Task { await spin() } }
            return
        }
        if stage == .boxes, !manual {
            if boxes == nil { Task { await tossBoxes() } } else { dealCards() }
            return
        }
        dealFromTable()
    }

    /// Go deals a kingdom on this press, not a spin, a toss or the next step: only then does it first ask who won.
    var goDeals: Bool {
        if busy || pending || stage == .wheel { return false }
        if stage == .boxes, !manual { return boxes != nil }
        return true
    }

    /// A kingdom for sure (Siri's "New kingdom"): from the boxes in hand, wherever the round stands.
    func dealSure() {
        guard !busy else { skipMoment(); return }   // a moment running: it hurries on, like Go
        if picking { finishPick(fill: true); return }
        dealFromTable()
    }

    private func dealFromTable() {
        // on the box grid the tapped boxes count, also none: Go is greyed out then, it does not fall back to the last ones
        if !onGrid, stage != .boxes || (boxes ?? []).isEmpty { startManual() }
        guard !(boxes ?? []).isEmpty else {
            model.warn(t("pickBoxFirst"))
            return
        }
        dealCards()
    }

    /// The box grid is on screen, where the boxes are tapped by hand.
    var onGrid: Bool { stage == .boxes && manual }

    /// Go has something to deal: not on the box grid with every box unticked.
    var canDeal: Bool { busy || !onGrid || !(boxes ?? []).isEmpty }

    func toggleBox(_ id: String) {
        guard manual, stage == .boxes else { return }
        var chosen = boxes ?? []
        if let index = chosen.firstIndex(of: id) {
            chosen.remove(at: index)
            unlockedBoxes.remove(id)
        } else {
            chosen.append(id)
            lockedBoxes.remove(id)
        }
        boxes = chosen
        withAnimation(.spring(duration: 0.3)) { hit = chosen }
        FairAudio.shared.play(.tin)
    }

    /// The cards of the chosen boxes that can be picked (web `poolFor`).
    var pickPool: Pool { model.engine().pool(boxes ?? []) }

    func toPick() {
        guard let boxes, !boxes.isEmpty else {
            model.warn(t("pickBoxFirst"))
            return
        }
        let pool = pickPool
        picks = picks.filter(pool.kingdom.contains)
        pickedLandscapes = pickedLandscapes.filter(pool.landscapes.contains)
        picking = true
        stage = .kingdom
    }

    func togglePick(_ key: String, landscape: Bool) {
        if landscape {
            if let index = pickedLandscapes.firstIndex(of: key) { pickedLandscapes.remove(at: index) } else { pickedLandscapes.append(key) }
        } else if let index = picks.firstIndex(of: key) {
            picks.remove(at: index)
        } else if picks.count >= 10 {
            model.warn(t("max10"))
            return
        } else {
            picks.append(key)
        }
        FairAudio.shared.play(.card)
    }

    /// A slide over the picker, as in Photos: the first card decides whether it selects or deselects.
    func startSlide(over cards: [PickCard], at index: Int) {
        let first = cards[index]
        let on = !(first.landscape ? pickedLandscapes : picks).contains(first.key)
        sliding = PickSlide(cards: cards, start: index, on: on, picks: picks, landscapes: pickedLandscapes)
        slide(to: index)
    }

    /// Every card from the first to this one follows the first; cards the finger went back over are as before the slide.
    func slide(to index: Int) {
        guard let sliding, sliding.cards.indices.contains(index) else { return }
        let start = sliding.start
        let range = sliding.cards[min(start, index)...max(start, index)]
        // from the first card on, so the ten are full where the finger got to
        let cards = index < start ? range.reversed() : Array(range)
        func result(_ before: [String], landscape: Bool) -> [String] {
            let keys = cards.filter { $0.landscape == landscape }.map(\.key)
            guard sliding.on else { return before.filter { !keys.contains($0) } }
            return keys.reduce(into: before) { if !$0.contains($1) { $0.append($1) } }
        }
        var kingdom = result(sliding.picks, landscape: false)
        if kingdom.count > 10 {
            if model.toast != t("max10") { model.warn(t("max10")) }   // once, not at every card the finger passes
            kingdom = Array(kingdom.prefix(10))
        }
        let landscapes = result(sliding.landscapes, landscape: true)
        guard kingdom != picks || landscapes != pickedLandscapes else { return }
        picks = kingdom
        pickedLandscapes = landscapes
        FairAudio.shared.play(.card)
    }

    func endSlide() { sliding = nil }

    /// Deals the picked cards; `fill` completes fewer than ten at random (web `finishManual`).
    func finishPick(fill: Bool) {
        guard let boxes, fill || picks.count >= 10 else { return }
        guard model.deal(boxes: boxes, picked: (picks, pickedLandscapes)) else { return }
        unlockedBoxes = []
        picking = false
        stage = .kingdom
        dealt()
    }

    /// The kingdom found for a described game goes on the table (web `wishPlay`).
    func play(_ found: WishResult) {
        guard !busy, model.deal(boxes: found.boxes, picked: (found.cards, []), avoid: found.avoid) else { return }
        showCurrent()
        dealt()
    }

    // MARK: timing

    /// Moves on by itself after a moment, unless the user acts first (web `autoNext`).
    func advance(after seconds: Double, _ step: @escaping @MainActor () async -> Void) {
        if showNext {
            showNext = false
            showCurrent()
            return
        }
        pending = true
        next = Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            // in a task of its own: the step sets `next`, which cancels this one, and a cancelled task no longer sleeps (#162)
            Task { @MainActor in
                guard self.pending else { return }   // the user or a friend's deal came first
                self.pending = false
                await step()
            }
        }
    }

    func advanceNow() {
        next = nil
        pending = false
        switch stage {
        case .wheel: Task { await toBoxes() }
        case .boxes: dealCards()
        case .kingdom: break
        }
    }

    /// Waits for the wheel to stop, ticking each time a segment passes the pointer (web `beep(1500, .02, .05)`).
    /// Follows the same curve as the animation, so the ticks slow down with it.
    private func tick(from start: Double, to target: Double, segment: Double, duration: Double) async {
        let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.9), endControlPoint: UnitPoint(x: 0.3, y: 1))
        let began = Date()
        var last = Int(start / segment)
        let haptic = UISelectionFeedbackGenerator()
        haptic.prepare()
        var felt = Date.distantPast
        while !skip {
            let progress = min(1, Date().timeIntervalSince(began) / duration)
            let now = Int((start + (target - start) * curve.value(at: progress)) / segment)
            if now != last {
                last = now
                FairAudio.shared.beep(1500, length: 0.02, volume: 0.05)
                // the fast start passes more segments than a hand can tell apart
                if Date().timeIntervalSince(felt) > 0.06 { felt = Date(); haptic.selectionChanged() }
            }
            if progress >= 1 { return }
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    /// Sleeps, or returns at once once the user skipped.
    private func wait(_ seconds: Double) async {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end && !skip {
            try? await Task.sleep(for: .milliseconds(30))
        }
    }
}

/// A card in the picker.
struct PickCard: Hashable {
    let key: String
    let landscape: Bool
}

/// A slide over the picker: its cards in reading order, where it began and what was picked before it.
struct PickSlide {
    let cards: [PickCard]
    let start: Int
    let on: Bool
    let picks: [String]
    let landscapes: [String]
}

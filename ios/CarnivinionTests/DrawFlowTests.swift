import Foundation
import Testing
@testable import Carnivinion

/// A round always starts with the boxes to tap; "Random" leads to the wheel.
@MainActor
struct DrawFlowTests {
    private func model(startPick: Bool = true) -> (AppModel, URL) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let model = AppModel(data: RandomizerTests.data, directory: dir)
        model.settings.owned = ["dominion"]
        model.settings.startPick = startPick
        return (model, dir)
    }

    @Test func aNewRoundStartsWithTheBoxesToTap() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        #expect(flow.stage == .boxes && flow.manual)
        flow.newRound()
        #expect(flow.stage == .boxes && flow.manual)
    }

    /// Only a deal lets the piles land one after another; opening the table again does not (#159).
    @Test func onlyADealMakesThePilesLand() {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        #expect(flow.dealtAt == .distantPast)
        flow.dealSure()
        let first = flow.dealtAt
        #expect(first.timeIntervalSinceNow > -5)
        flow.showCurrent()
        #expect(flow.dealtAt == first)
        flow.dealSure()
        let second = flow.dealtAt
        #expect(second > first)
        flow.toPick()
        flow.finishPick(fill: true)
        let third = flow.dealtAt
        #expect(third > second)
        let cards = Array(flow.pickPool.kingdom.prefix(10))
        flow.play(WishResult(boxes: ["dominion"], cards: cards, score: 0, labels: [:], avoid: []))
        #expect(flow.dealtAt > third)
    }

    /// The toss after a spin runs in a task that is not cancelled: there its waits would not sleep but keep the processor busy (#162).
    @Test func aTossAfterASpinCanSleep() async {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        flow.toWheel()
        flow.count = 1
        let cancelled = await withCheckedContinuation { done in
            flow.advance(after: 0) {
                await flow.tossBoxes()
                done.resume(returning: Task.isCancelled)
            }
        }
        #expect(!cancelled)
        #expect(flow.boxes == ["dominion"])
        flow.toWheel()   // nothing is dealt after the test
    }

    /// Until the next step starts it counts as pending, so a friend's deal in that very moment still calls it off (#162).
    @Test func theNextStepIsPendingUntilItStarts() async {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        var ran = false
        flow.advance(after: 0) { ran = true }
        while flow.pending { await Task.yield() }
        #expect(ran)
    }

    /// A toast shakes for what did not work, not for news (#161).
    @Test func onlyAWarningShakesTheToast() {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue"]
        let flow = DrawFlow(model: model)
        model.toast = "saved"
        #expect(model.warnings == 0)
        flow.toPick()   // no box is ticked
        #expect(model.toast == t("pickBoxFirst") && model.warnings == 1)
    }

    /// The first launch owns only Dominion: it starts ticked, so Go deals at once.
    @Test func theOnlyBoxStartsTicked() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        #expect(flow.boxes == ["dominion"] && flow.hit == ["dominion"])
        model.settings.owned = ["dominion", "intrigue"]
        flow.newRound()
        #expect(flow.boxes == [] && flow.hit.isEmpty)
    }

    /// History is no tab: its ✕ returns to where it was opened, and opening a game from it shows the table.
    @Test func historyClosesBackToWhereItWasOpened() {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        model.tab = .kingdom
        model.showHistory()
        #expect(model.tab == .history)
        model.closeHistory()
        #expect(model.tab == .kingdom)
        model.tab = .podium
        model.showHistory()
        model.showHistory()   // a second open keeps the way back
        model.closeHistory()
        #expect(model.tab == .podium)
        model.showHistory()
        model.open(Game(kingdom: Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: [])))
        #expect(model.tab == .kingdom)
    }

    @Test func theWheelStaysOneTapAway() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        flow.toggleBox("dominion")
        flow.toWheel()
        #expect(flow.stage == .wheel && !flow.manual)
        #expect(flow.boxes == nil && flow.hit.isEmpty)
    }

    /// The switch is gone from Optionen: who had it off must not be stuck on the wheel (its stored value stays).
    @Test func theHiddenStartSwitchNoLongerLeadsToTheWheel() {
        let (model, dir) = model(startPick: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        #expect(flow.stage == .boxes && flow.manual)
        flow.toWheel()
        flow.newRound()
        #expect(flow.stage == .boxes && flow.manual)
    }

    @Test func aNewRoundRemembersTheLastBoxes() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(model.deal(boxes: ["dominion"]))
        let flow = DrawFlow(model: model)
        flow.newRound()
        #expect(flow.stage == .boxes && flow.manual)
        #expect(flow.boxes == ["dominion"] && flow.hit == ["dominion"])
    }

    /// On the wheel Go is the wheel's own step (owner 2026-12-19): it spins, it does not skip to a kingdom from the last boxes.
    @Test func goOnTheWheelSpinsInsteadOfDealing() {
        let (model, dir) = model(startPick: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(model.deal(boxes: ["dominion"]))
        let first = model.currentGameID
        let flow = DrawFlow(model: model)
        flow.toWheel()
        flow.dealNow()
        #expect(flow.stage == .wheel)
        #expect(model.currentGameID == first && model.history.count == 1, "no kingdom dealt yet")
    }

    /// Who won is asked only when Go deals, so the wheel's spin, toss and deal ask once, not three times.
    @Test func goDealsOnlyOnTheTable() {
        let (model, dir) = model(startPick: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(model.deal(boxes: ["dominion"]))
        let flow = DrawFlow(model: model)
        flow.showCurrent()
        #expect(flow.goDeals, "on the table Go re-deals")
        flow.toWheel()
        #expect(!flow.goDeals, "on the wheel Go spins")
    }

    /// Siri's "New kingdom" deals from the boxes in hand also when the wheel is on screen.
    @Test func dealSureDealsFromTheWheel() {
        let (model, dir) = model(startPick: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(model.deal(boxes: ["dominion"]))
        let first = model.currentGameID
        let flow = DrawFlow(model: model)
        flow.toWheel()
        flow.dealSure()
        #expect(flow.stage == .kingdom && !flow.picking)
        #expect(model.currentGameID != first && model.currentGame?.kingdom.boxes == ["dominion"])
    }

    /// Re-dealing replaces the kingdom on the table while nobody played it; a started game, a favourite,
    /// one dealt longer ago than the play time (opened from the history, or played off screen) or one with a result stays.
    @Test func reDealingReplacesAnUnplayedKingdom() throws {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(model.deal(boxes: ["dominion"]))
        #expect(model.deal(boxes: ["dominion"]))
        #expect(model.history.count == 1)
        let id = try #require(model.currentGameID)
        let keeps: [(inout Game) -> Void] = [{ $0.started = 1 }, { $0.favorite = true },
                                             { $0.date = Date(timeIntervalSinceNow: -Double(model.settings.playMin) * 60 - 1) },
                                             { $0.result = GameResult(p: ["Ann", "Ben"], w: ["Ann"]) }]
        for keep in keeps {
            let index = try #require(model.history.firstIndex { $0.id == model.currentGameID })
            keep(&model.history[index])
            #expect(model.deal(boxes: ["dominion"]))
        }
        #expect(model.history.count == 5 && model.history.contains { $0.id == id })
    }

    @Test func goWithoutAnyKingdomAsksForBoxes() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue"]   // one box alone starts ticked
        let flow = DrawFlow(model: model)
        flow.dealNow()
        #expect(flow.stage == .boxes && model.history.isEmpty && model.toast != nil)
    }

    @Test func goDealsTheBoxesTappedOnTheGrid() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue"]
        #expect(model.deal(boxes: ["dominion"]))
        let flow = DrawFlow(model: model)
        flow.newRound()
        flow.toggleBox("dominion")
        flow.toggleBox("intrigue")
        flow.dealNow()
        #expect(flow.stage == .kingdom && model.currentGame?.kingdom.boxes == ["intrigue"])
    }

    /// A box held down in the roof is left out of every Go until it is held again (owner 2026-12-20).
    @Test func goLeavesOutALockedBox() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue"]
        #expect(model.deal(boxes: ["dominion", "intrigue"]))
        let flow = DrawFlow(model: model)
        flow.toggleLock("dominion")
        flow.toggleLock("intrigue")
        flow.toggleLock("intrigue")   // unlocked again
        #expect(flow.lockedBoxes == ["dominion"])
        flow.dealNow()
        #expect(flow.stage == .kingdom && model.currentGame?.kingdom.boxes == ["intrigue"])
        #expect(flow.lockedBoxes == ["dominion"], "stays locked")
        flow.toggleLock("dominion")
        flow.newRound()
        #expect(flow.boxes == ["intrigue", "dominion"], "held again: back in the next Go")
        flow.toggleLock("intrigue")
        flow.toggleBox("intrigue")   // unticked, as it was ticked
        flow.toggleBox("intrigue")   // ticking a locked box on the grid unlocks it
        #expect(flow.lockedBoxes.isEmpty)
    }

    /// The only box cannot be locked: Go would deal it anyway.
    @Test func theOnlyBoxCannotBeLocked() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        flow.toggleLock("dominion")
        #expect(flow.lockedBoxes.isEmpty)
    }

    /// An unlocked box stays back in through a trip to the box grid and back to the table.
    @Test func anUnlockOutlivesTheGrid() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue"]
        #expect(model.deal(boxes: ["intrigue"]))
        let flow = DrawFlow(model: model)
        flow.toggleLock("dominion")
        flow.toggleLock("dominion")   // held again: back in
        flow.newRound()
        flow.showCurrent()
        flow.dealNow()
        #expect(model.currentGame?.kingdom.boxes == ["intrigue", "dominion"])
        #expect(flow.unlockedBoxes.isEmpty, "dealt")
    }

    @Test func goWithEveryBoxUntickedDealsNothing() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue"]
        #expect(model.deal(boxes: ["intrigue"]))
        let flow = DrawFlow(model: model)
        flow.newRound()
        flow.toggleBox("intrigue")   // the last box was ticked again: untick it, nothing is chosen
        flow.dealNow()
        #expect(flow.stage == .boxes && flow.boxes == [] && model.history.count == 1)
        #expect(!flow.canDeal)
    }

    @Test func goInThePickerKeepsTheTappedBoxesAndThePicks() throws {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue"]
        #expect(model.deal(boxes: ["dominion"]))
        let flow = DrawFlow(model: model)
        flow.newRound()
        flow.toggleBox("dominion")
        flow.toggleBox("intrigue")
        flow.toPick()
        let card = try #require(flow.pickPool.kingdom.first)
        flow.togglePick(card, landscape: false)
        flow.dealNow()
        #expect(flow.stage == .kingdom && !flow.picking)
        #expect(model.currentGame?.kingdom.boxes == ["intrigue"])
        #expect(model.currentGame?.kingdom.supply.contains(card) == true)
        #expect(model.currentGame?.kingdom.supply.count == 10)
    }

    @Test func goIgnoresAFriendsGameForTheLastBoxes() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue"]
        #expect(model.deal(boxes: ["dominion"]))
        model.history[0].started = 1   // played, so the next deal does not replace it
        #expect(model.deal(boxes: ["intrigue"]))
        model.history[0].syncID = "friend"
        model.currentGameID = nil
        let flow = DrawFlow(model: model)
        flow.newRound()
        #expect(flow.boxes == ["dominion"])
    }

    /// "Who won?" before Go from the table and the wheel; never on the box grid, where Go deals at once
    /// (owner 2026-12-19), and never in the card picker.
    @Test func aPlayedGameAsksForItsResultOnEveryStep() {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(model.deal(boxes: ["dominion"]))
        let flow = DrawFlow(model: model)
        #expect(!flow.asksForResult)
        model.settings.askRes = true
        model.tablePassed(seconds: Double(model.settings.playMin) * 60)
        #expect(flow.asksForResult)
        flow.startManual()
        #expect(flow.stage == .boxes && !flow.asksForResult)
        flow.toWheel()
        #expect(flow.asksForResult)
        flow.startManual()
        flow.toPick()
        #expect(!flow.asksForResult)
    }

    @Test func goDuringAMomentDealsNothing() {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(model.deal(boxes: ["dominion"]))
        let flow = DrawFlow(model: model)
        flow.busy = true
        flow.dealNow()
        #expect(model.history.count == 1 && flow.stage == .kingdom)
    }

    /// The Black Market deck stays the same over a tab or view switch, and is new after a redraw or another kingdom.
    @Test func theBlackMarketDeckIsKeptForTheGameOnTheTable() {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        model.settings.owned = ["dominion", "intrigue", "seaside", "prosperity"]
        #expect(model.deal(boxes: ["dominion"]))
        let flow = DrawFlow(model: model)
        let deck = flow.blackMarketDeck()
        #expect(deck.count == 15)
        #expect(flow.blackMarketDeck() == deck)
        var redrawn = flow.blackMarketDeck(redraw: true)
        for _ in 0..<5 where redrawn == deck { redrawn = flow.blackMarketDeck(redraw: true) }
        #expect(redrawn != deck)
        #expect(flow.blackMarketDeck() == redrawn)
        #expect(model.deal(boxes: ["intrigue"]))
        let next = flow.blackMarketDeck()
        #expect(next != redrawn)
        #expect(next.allSatisfy { !(model.currentGame?.kingdom.inGame.contains($0) ?? true) })
    }

    /// A slide over the card picker works as in Photos (#129).
    @Test func aSlideSelectsTheRangeAndGoingBackUndoesIt() {
        let (model, dir) = model()
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        let cards = (0..<14).map { PickCard(key: "k\($0)", landscape: $0 > 11) }
        flow.picks = ["k3"]
        flow.startSlide(over: cards, at: 1)
        #expect(flow.picks == ["k3", "k1"])
        flow.slide(to: 5)
        #expect(flow.picks == ["k3", "k1", "k2", "k4", "k5"])
        flow.slide(to: 0)
        #expect(flow.picks == ["k3", "k1", "k0"])
        flow.slide(to: 13)   // over the end of the kingdom cards into the landscapes: ten and no more
        #expect(flow.picks == ["k3", "k1", "k2", "k4", "k5", "k6", "k7", "k8", "k9", "k10"])
        #expect(flow.pickedLandscapes == ["k12", "k13"])
        flow.slide(to: 14)   // a card the slide does not know: nothing happens
        #expect(flow.pickedLandscapes == ["k12", "k13"])
        flow.endSlide()
        flow.startSlide(over: cards, at: 4)   // begun on a picked card: it deselects
        flow.slide(to: 2)
        #expect(flow.picks == ["k1", "k5", "k6", "k7", "k8", "k9", "k10"])
        flow.endSlide()
        #expect(flow.sliding == nil)
    }

    @Test func theCardUnderTheFingerIsFound() {
        let grid = PickGrid(first: 20, count: 5, columns: 3)
        let frame = CGRect(x: 10, y: 100, width: 320, height: 210)   // cards 100 × 100, 10 apart
        func card(_ x: CGFloat, _ y: CGFloat) -> Int? { grid.card(at: CGPoint(x: x, y: y), in: frame, gap: CGSize(width: 10, height: 10)) }
        #expect(card(15, 105) == 20)
        #expect(card(325, 105) == 22)
        #expect(card(125, 215) == 24)
        #expect(card(325, 215) == nil)   // past the last card
        #expect(card(15, 90) == nil)
    }

    @Test func oldSettingsStartWithTheBoxes() throws {
        let settings = try JSONDecoder().decode(Settings.self, from: Data("{}".utf8))
        #expect(settings.startPick)
    }
}

import Foundation
import Testing
@testable import Carnivinion

/// A round starts with the boxes to tap unless the wheel is asked for in the settings; "Random" leads to the wheel.
@MainActor
struct DrawFlowTests {
    private func model(startPick: Bool) -> (AppModel, URL) {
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

    @Test func theWheelStaysOneTapAway() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        flow.toggleBox("dominion")
        flow.go(to: .wheel)
        #expect(flow.stage == .wheel && !flow.manual)
        #expect(flow.boxes == nil && flow.hit.isEmpty)
    }

    @Test func withTheSwitchOffARoundStartsOnTheWheel() {
        let (model, dir) = model(startPick: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        #expect(flow.stage == .wheel && !flow.manual)
        flow.newRound()
        #expect(flow.stage == .wheel && !flow.manual)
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

    @Test func goDealsFromTheLastBoxesWherever() {
        let (model, dir) = model(startPick: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(model.deal(boxes: ["dominion"]))
        let first = model.currentGameID
        let flow = DrawFlow(model: model)
        flow.go(to: .wheel)
        flow.dealNow()
        #expect(flow.stage == .kingdom && !flow.picking)
        #expect(model.currentGameID != first && model.history.count == 2)
        #expect(model.currentGame?.kingdom.boxes == ["dominion"])
    }

    @Test func goWithoutAnyKingdomAsksForBoxes() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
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
        #expect(model.deal(boxes: ["intrigue"]))
        model.history[0].syncID = "friend"
        model.currentGameID = nil
        let flow = DrawFlow(model: model)
        flow.newRound()
        #expect(flow.boxes == ["dominion"])
    }

    @Test func oldSettingsStartWithTheBoxes() throws {
        let settings = try JSONDecoder().decode(Settings.self, from: Data("{}".utf8))
        #expect(settings.startPick)
    }
}

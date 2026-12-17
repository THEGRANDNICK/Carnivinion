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
        model.settings.fast = false
        model.settings.startPick = startPick
        return (model, dir)
    }

    @Test func aNewRoundStartsWithTheBoxesToTap() {
        let (model, dir) = model(startPick: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let flow = DrawFlow(model: model)
        #expect(flow.stage == .boxes && flow.manual)
        flow.newRound(quick: false)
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

    @Test func oldSettingsStartWithTheBoxes() throws {
        let settings = try JSONDecoder().decode(Settings.self, from: Data("{}".utf8))
        #expect(settings.startPick)
    }
}

import Foundation
import Testing
@testable import Carnivinion

/// "Neues Königreich" from Siri does what the round Go does (#26).
@MainActor struct ShortcutsTests {
    @Test func theIntentOpensTheKingdomAndDeals() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: RandomizerTests.data, directory: dir)
        model.tab = .settings
        NewKingdomIntent.run(on: model)
        #expect(model.tab == .kingdom && model.goDeal)
    }
}

import Foundation
import Testing
@testable import Carnivinion

/// The web's `modeNeed` and the shared-kingdom mark (`k.shared`).
struct BoxAndModeTests {
    private func engine(owning boxes: Set<String>) -> Randomizer<SeededGenerator> {
        var settings = Settings()
        settings.owned = boxes
        return Randomizer(data: RandomizerTests.data, settings: settings, rng: SeededGenerator(state: 1))
    }

    @Test func modesNameTheBoxTheyNeed() {
        let base = engine(owning: ["dominion"])
        #expect(base.modeNeed("normal") == nil)
        #expect(base.modeNeed("colony") == .box("prosperity"))
        #expect(base.modeNeed("shelter") == .box("darkAges"))
        #expect(base.modeNeed("landscape") == .landscapes)
        #expect(base.modeNeed("night") == .box("nocturne"))
        let more = engine(owning: ["dominion", "prosperity", "darkAges", "seaside", "adventures"])
        for mode in ["colony", "shelter", "landscape", "night"] { #expect(more.modeNeed(mode) == nil, "\(mode)") }
    }

    @Test func sharedMarkIsStoredAndOptional() throws {
        let old = try JSONDecoder().decode(Kingdom.self, from: Data(#"{"boxes":[],"supply":["Village"],"landscapes":[]}"#.utf8))
        #expect(!old.shared)
        var kingdom = old
        kingdom.shared = true
        let again = try JSONDecoder().decode(Kingdom.self, from: JSONEncoder().encode(kingdom))
        #expect(again.shared)
    }

    @MainActor @Test func aKingdomFromACodeIsMarkedSharedButNotATableScan() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: RandomizerTests.data, directory: dir)
        model.settings.owned = ["dominion"]
        let kingdom = Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: [])
        model.play(kingdom)
        #expect(model.currentGame?.kingdom.shared == true)
        model.play(kingdom, scanned: true)
        #expect(model.currentGame?.kingdom.shared == false)
    }
}

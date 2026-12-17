import Foundation
import Testing
@testable import Carnivinion

/// Favourites kept by name (web `ST.favorites`).
struct FavoritesTests {
    @Test func aRenamedFavouriteKeepsItsNameAfterSaving() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: BackupTests.data, directory: dir)
        model.saveFavorite(Kingdom(boxes: ["dominion"], supply: ["Village"], landscapes: []), name: "Old")
        model.settings.favorites[0].name = "Friday night"
        model.save()
        let again = AppModel(data: BackupTests.data, directory: dir)
        #expect(again.settings.favorites.map(\.name) == ["Friday night"])
        let decoded = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(model.settings))
        #expect(decoded.favorites == model.settings.favorites)
    }
}

import Testing
@testable import Carnivinion

/// The table's mats and tokens find their imported `setup_` pictures, as on the website (`setupTargets`, `setupPhoto`).
struct SetupPhotoTests {
    @Test func namesMatchTheirPieces() {
        #expect(SetupPhoto.targets("Exile mat") == ["exile"])
        #expect(SetupPhoto.targets("tavermat") == ["tavern"])
        #expect(SetupPhoto.targets("Coffers-Villagers mat") == ["coffers", "villagers"])
        #expect(SetupPhoto.targets("holiday") == nil)
    }

    @Test func theMostSpecificPictureWins() {
        let keys = ["setup:cointokens", "setup:coffersmat", "Village", "setup:exilemat"]
        #expect(SetupPhoto.key(for: "coffers", in: keys) == "setup:coffersmat")
        #expect(SetupPhoto.key(for: "exile", in: keys) == "setup:exilemat")
        #expect(SetupPhoto.key(for: "trade", in: keys) == "setup:cointokens")
        #expect(SetupPhoto.key(for: "tavern", in: keys) == nil)
    }
}

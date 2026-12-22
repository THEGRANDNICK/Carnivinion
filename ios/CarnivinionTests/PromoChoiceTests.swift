import XCTest
@testable import Carnivinion

/// The promo pack in Optionen: all, some or none of its cards.
final class PromoChoiceTests: XCTestCase {
    private let all = ["Captain", "Church", "Envoy"]

    func testAllWhenNoneIsNamed() {
        var settings = Settings()
        settings.owned = ["promo"]
        XCTAssertEqual(settings.chosenPromos(of: all), Set(all))
    }

    func testOneOffKeepsTheOthers() {
        var settings = Settings()
        settings.owned = ["promo"]
        settings.setPromo("Church", on: false, of: all)
        XCTAssertEqual(settings.chosenPromos(of: all), ["Captain", "Envoy"])
        settings.setPromo("Church", on: true, of: all)
        XCTAssertEqual(settings.promos, [], "all again: the list is empty, so new promos join by themselves")
    }

    func testTheLastOneOffTakesThePackAway() {
        var settings = Settings()
        settings.owned = ["promo", "base"]
        settings.promos = ["Envoy"]
        settings.setPromo("Envoy", on: false, of: all)
        XCTAssertEqual(settings.owned, ["base"])
        XCTAssertEqual(settings.chosenPromos(of: all), [])
    }

    func testOneOnFromNoneTakesOnlyThatOne() {
        var settings = Settings()
        settings.owned = []
        settings.setPromo("Envoy", on: true, of: all)
        XCTAssertEqual(settings.chosenPromos(of: all), ["Envoy"])
    }
}

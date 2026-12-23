import XCTest

/// A long press on a kingdom card offers "Random replacement", which swaps the card on the table.
final class PileMenuUITests: XCTestCase {
    func testLongPressReplacesACard() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        app.launch()
        let settings = app.buttons["tab-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let selectAll = app.buttons["selectAll"]
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        selectAll.tap()
        app.buttons["tab-kingdom"].tap()
        // a table from an earlier run is used as it is; otherwise the round Go deals the cards
        let piles = app.buttons.matching(identifier: "tablePile")
        for _ in 0..<5 where !piles.firstMatch.waitForExistence(timeout: 6) {
            app.buttons["tab-go"].tap()
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 2) { noResult.tap() }
        }
        XCTAssertTrue(piles.firstMatch.waitForExistence(timeout: 10))
        sleep(2)   // the cards settle on the table
        // the first pile on screen; its name must be gone after the swap (counting every pile is unreliable:
        // the lazy grid loads and drops piles as the table moves)
        let pile = piles.allElementsBoundByIndex.first { $0.isHittable } ?? piles.firstMatch
        let name = pile.label
        pile.press(forDuration: 1.2)
        let replace = app.buttons.matching(NSPredicate(format: "label IN %@", ["Zufällig ersetzen", "Random replacement"])).firstMatch
        XCTAssertTrue(replace.waitForExistence(timeout: 5))
        keep("pile-menu")
        replace.tap()
        let gone = app.buttons.matching(NSPredicate(format: "identifier == 'tablePile' AND label == %@", name))
        let changed = expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: gone)
        wait(for: [changed], timeout: 10)
        // "Mehr" on the table offers the live table (#117)
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.buttons["sharePlay"].waitForExistence(timeout: 5), "no SharePlay row in More")
        sleep(1)
        keep("more-shareplay")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

import XCTest

/// The card picker as in Photos (#129): slide sideways to pick several, drag up to scroll, hold to open a card.
final class PickUITests: XCTestCase {
    func testSlideHoldAndScroll() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        app.launch()
        let grid = app.buttons["myBoxes"]
        if !grid.waitForExistence(timeout: 8) {   // a game from an earlier run is still on the table
            app.buttons["tab-go"].press(forDuration: 1)
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        }
        XCTAssertTrue(grid.waitForExistence(timeout: 5))
        if !openPicker(app) {   // no box ticked yet
            app.buttons["Dominion"].firstMatch.tap()
            XCTAssertTrue(openPicker(app), "no card picker")
        }
        keep("pick-0")
        let tile = { (names: [String]) in app.buttons.matching(NSPredicate(format: "label IN %@", names)).firstMatch }
        tile(["Cellar", "Burggraben"]).press(forDuration: 0.05, thenDragTo: tile(["Moat", "Keller"]))   // the first row
        for names in [["Cellar, ✓", "Burggraben, ✓"], ["Chapel, ✓", "Kapelle, ✓"], ["Moat, ✓", "Keller, ✓"]] {
            XCTAssertTrue(tile(names).waitForExistence(timeout: 3), "a slide over a row picks its three cards")
        }
        sleep(1)
        keep("pick-slide")
        let village = tile(["Village", "Dorf"])
        let before = village.frame.minY
        village.press(forDuration: 0.05, thenDragTo: tile(["Cellar, ✓", "Burggraben, ✓"]))
        sleep(1)
        XCTAssertTrue(village.exists, "a drag up picks nothing")
        XCTAssertLessThan(village.frame.minY, before - 40, "a drag up scrolls")
        keep("pick-scrolled")
        village.press(forDuration: 1)
        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Schließen", "Close"])).firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5), "a hold opens the card")
        keep("pick-hold")
        close.tap()
        sleep(1)
        village.tap()   // the hold is over: the next tap picks
        XCTAssertTrue(tile(["Village, ✓", "Dorf, ✓"]).waitForExistence(timeout: 3), "a tap after a hold picks")
    }

    private func openPicker(_ app: XCUIApplication) -> Bool {
        app.buttons["tab-more"].tap()
        let pick = app.buttons["pickCards"]
        XCTAssertTrue(pick.waitForExistence(timeout: 5))
        guard pick.isEnabled else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()   // beside the sheet: closes it
            sleep(1)
            return false
        }
        pick.tap()
        return app.textFields.firstMatch.waitForExistence(timeout: 5)
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

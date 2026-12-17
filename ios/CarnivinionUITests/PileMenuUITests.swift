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
        // a table from an earlier run is used as it is; otherwise the primary button leads on until the cards lie
        let piles = app.buttons.matching(identifier: "tablePile")
        for _ in 0..<5 where !piles.firstMatch.waitForExistence(timeout: 6) {
            app.buttons["primaryAction"].tap()
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 2) { noResult.tap() }
        }
        XCTAssertTrue(piles.firstMatch.waitForExistence(timeout: 10))
        sleep(2)   // the cards settle on the table
        let before = Set(piles.allElementsBoundByIndex.map(\.label))
        piles.firstMatch.press(forDuration: 1.2)
        let replace = app.buttons.matching(NSPredicate(format: "label IN %@", ["Zufällig ersetzen", "Random replacement"])).firstMatch
        XCTAssertTrue(replace.waitForExistence(timeout: 5))
        keep("pile-menu")
        replace.tap()
        let changed = expectation(for: NSPredicate { _, _ in Set(piles.allElementsBoundByIndex.map(\.label)) != before },
                                  evaluatedWith: nil)
        wait(for: [changed], timeout: 5)
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

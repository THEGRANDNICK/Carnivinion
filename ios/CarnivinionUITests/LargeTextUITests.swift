import XCTest

/// At the largest text size the page texts wrap or stand under each other: nothing is squeezed or broken inside a word (#124).
final class LargeTextUITests: XCTestCase {
    /// German has the long words. Every box is owned, so each has its tile and its row.
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE",
                                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        app.buttons["tab-settings"].tap()
        XCTAssertTrue(app.buttons["selectAll"].waitForExistence(timeout: 10))
        app.buttons["selectAll"].tap()
        return app
    }

    func testOptionsKeepTheirWordsWhole() {
        let app = launch()
        keep("largest-options")
        let all = app.buttons["selectAll"].frame, none = app.buttons["Keine"].frame
        XCTAssertGreaterThanOrEqual(none.minY, all.maxY, "\"Keine\" squeezes \"Alle auswählen\"")
        // their tap areas reach 10 points over each other
        let first = app.buttons["1. Ed."].firstMatch.frame, second = app.buttons["2. Ed."].firstMatch.frame
        XCTAssertGreaterThanOrEqual(second.midY, first.maxY, "the editions squeeze each other")
        // one word, one line: as high as a short name
        let line = app.staticTexts["Seaside"].frame.height
        for name in ["Renaissance", "Promokarten"] {
            XCTAssertLessThanOrEqual(app.staticTexts[name].firstMatch.frame.height, line + 2, "\(name) is broken inside the word")
        }
    }

    func testKingdomPageKeepsItsWordsWhole() {
        let app = launch()
        app.buttons["tab-kingdom"].tap()
        if !app.buttons["myBoxes"].waitForExistence(timeout: 5) {   // a game from an earlier run is still on the table
            app.buttons["tab-go"].press(forDuration: 1)
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        }
        let daily = app.buttons["dailyKingdom"]
        XCTAssertTrue(daily.waitForExistence(timeout: 5))
        keep("largest-kingdom")
        XCTAssertGreaterThanOrEqual(app.buttons["modeMenu"].frame.midY, daily.frame.maxY, "the signs squeeze each other")
        // the tiles have the whole width, so a name has room beside the tick
        let short = app.buttons["Seaside"].frame, next = app.buttons["Die Intrige"].frame
        XCTAssertEqual(short.minX, next.minX, accuracy: 1, "two tiles share a row")
        XCTAssertGreaterThan(short.width, app.frame.width * 0.8)
        // "Meine Erweiterungen" wraps instead of ending in "…"
        XCTAssertGreaterThan(app.buttons["myBoxes"].frame.height, short.height * 1.3, "\"Meine Erweiterungen\" is cut off")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

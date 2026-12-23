import XCTest

/// At the largest text size the page texts wrap or stand under each other: nothing is squeezed or broken inside a word (#124).
final class LargeTextUITests: XCTestCase {
    private func launch(_ language: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour", "-AppleLanguages", "(\(language))", "-AppleLocale", language == "de" ? "de_DE" : "en_US",
                                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        return app
    }

    /// German has the long words. Every box is owned, so each has its tile and its row.
    private func launch() -> XCUIApplication {
        let app = launch("de")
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
        let first = app.buttons["1. Ed."].firstMatch, second = app.buttons["2. Ed."].firstMatch
        XCTAssertGreaterThanOrEqual(second.frame.midY, first.frame.maxY, "the editions squeeze each other")
        if first.frame.maxY > app.frame.height * 0.75 {   // a small iPhone: out from behind the tab bar
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
        }
        // a tap low on the upper one is not taken by the one below
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        XCTAssertTrue(first.isSelected, "a tap low on \"1. Ed.\" picks another edition")
        app.buttons["Beide"].firstMatch.tap()   // as the other tests expect it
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
        // the longest mode name keeps to one line, like the short one
        let sign = app.buttons["modeMenu"]
        pickMode("landscape", app)
        keep("largest-mode")
        let long = sign.frame.height
        pickMode("normal", app)
        XCTAssertLessThan(long, sign.frame.height + 20, "\"Landschaftsfest\" is broken inside the word")
    }

    private func pickMode(_ id: String, _ app: XCUIApplication) {
        app.buttons["modeMenu"].tap()
        let row = app.buttons["mode-" + id]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
    }

    func testTableInGerman() {
        let app = table("de", heading: "Königreich", mode: "Landschaftsfest")
        let mat = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Eingeborenendorf-Tableau")).firstMatch
        for _ in 0..<8 where !mat.exists || mat.frame.maxY > app.frame.height * 0.8 { app.swipeUp(velocity: .slow) }
        keep("largest-mat")
        XCTAssertTrue(mat.exists)
        XCTAssertGreaterThanOrEqual(mat.frame.minX, 0, "the mat's name runs off the screen")
        XCTAssertLessThanOrEqual(mat.frame.maxX, app.frame.width, "the mat's name runs off the screen")
    }

    func testTableInEnglish() { _ = table("en", heading: "Kingdom", mode: "Landscape fair") }

    /// A shared kingdom with the longest mode name and the longest mat name (Native Village) on the table.
    private func table(_ language: String, heading: String, mode: String) -> XCUIApplication {
        let app = launch(language)
        XCTAssertTrue(app.buttons["tab-go"].waitForExistence(timeout: 10))
        if let link = URL(string: "carnivinion://kingdom#c=gEAAtHSOQsA4q8lCGpN2yEfIAAA6") { app.open(link) }
        let sign = app.buttons[mode]
        XCTAssertTrue(sign.waitForExistence(timeout: 10), "the shared kingdom is not on the table")
        keep("largest-table-" + language)
        // the tab at the bottom has the same name
        let title = app.staticTexts.matching(identifier: heading).allElementsBoundByIndex.map(\.frame)
            .first { $0.midY < app.frame.height * 0.7 }
        XCTAssertGreaterThanOrEqual(title?.minY ?? 0, sign.frame.maxY - 5, "the mode sign covers \"\(heading)\"")
        return app
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

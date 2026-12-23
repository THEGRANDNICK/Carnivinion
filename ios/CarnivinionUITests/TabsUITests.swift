import XCTest

/// Opens the app and visits every tab of the fairground tab bar, with the round "Go" between them, and History from the
/// Podium; works in any language.
final class TabsUITests: XCTestCase {
    func testAllTabsOpen() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        // CI's screenshot job sets the language or text size (#34): TEST_RUNNER_SCREEN_ARGS="-AppleLanguages (de)"
        app.launchArguments += (ProcessInfo.processInfo.environment["SCREEN_ARGS"] ?? "").split(separator: " ").map(String.init)
        app.launch()
        XCTAssertTrue(app.buttons["tab-go"].waitForExistence(timeout: 10), "no Go button")
        for tab in ["kingdom", "saved", "settings"] {
            let button = app.buttons["tab-\(tab)"]
            XCTAssertTrue(button.waitForExistence(timeout: 10), "no tab \(tab)")
            button.tap()
            XCTAssertTrue(button.isSelected, "tab \(tab) is not shown as open")
            sleep(1)   // the raven settles on the open tab
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = "tab-\(tab)"
            shot.lifetime = .keepAlways
            add(shot)
        }
        // the round Go stands exactly in the middle of the bar
        XCTAssertEqual(app.buttons["tab-go"].frame.midX, app.frame.midX, accuracy: 2, "the Go button is not centred")
        XCTAssertFalse(app.buttons["tab-history"].exists, "History is still in the tab bar")
        // History opens from the Podium and closes back to it
        app.buttons["tab-saved"].tap()
        let toHistory = app.buttons["toHistory"]
        XCTAssertTrue(toHistory.waitForExistence(timeout: 5), "no History stall on the Podium")
        // the header's stalls stand as close together as the buttons under the podium's table: 8 points
        let stalls = ["toHistory", "headerLanguage", "music"].map { app.buttons[$0].frame }
        for (left, right) in zip(stalls, stalls.dropFirst()) {
            XCTAssertLessThanOrEqual(right.minX - left.maxX, 8.5, "the header's buttons stand too far apart")
        }
        XCTAssertEqual(stalls[1].minX - stalls[0].maxX, stalls[2].minX - stalls[1].maxX, accuracy: 0.5, "uneven gaps in the header")
        toHistory.tap()
        let close = app.buttons["closeHistory"]
        XCTAssertTrue(close.waitForExistence(timeout: 5), "History did not open")
        XCTAssertTrue(app.buttons["favFilter"].exists)
        close.tap()
        XCTAssertTrue(app.buttons["tab-saved"].isSelected, "History did not close back to the Podium")
    }

    /// At the largest text size the bars keep their shape, so the names in them are not cut off.
    func testBarsStopGrowingAtTheLargestText() {
        var heights: [CGFloat] = [], more: [CGFloat] = [], titles: [CGFloat] = []
        for size in ["L", "AccessibilityXXXL"] {
            let app = XCUIApplication()
            app.launchArguments += ["-noTour", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + size]
            app.launch()
            let tab = app.buttons["tab-kingdom"]
            XCTAssertTrue(tab.waitForExistence(timeout: 10))
            heights.append(tab.frame.height)
            more.append(app.buttons["tab-more"].frame.height)
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = "bars-" + size
            shot.lifetime = .keepAlways
            add(shot)
            app.buttons["tab-saved"].tap()
            let title = app.staticTexts["pageTitle"]
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            titles.append(title.frame.height)
            app.terminate()
        }
        XCTAssertLessThan(heights[1] - heights[0], 6, "the tab bar grows with the largest text")
        XCTAssertLessThan(more[1] - more[0], 6, "\"Mehr\" grows with the largest text")
        XCTAssertGreaterThan(titles[1], titles[0] + 6, "the page's own text no longer grows")
    }

    /// The header's "DE ▾" chip beside the lute opens the fair's language sheet; a row switches the app's language.
    func testHeaderChipSwitchesTheLanguage() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        let chip = app.buttons["headerLanguage"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "no language chip in the header")
        XCTAssertGreaterThanOrEqual(chip.frame.height, 44, "the chip is smaller than a finger")
        let start = chip.value as? String
        for code in start == "English" ? ["de", "en"] : ["en", "de"] {
            chip.tap()
            let row = app.buttons["lang-\(code)"]
            XCTAssertTrue(row.waitForExistence(timeout: 5), "no row for \(code)")
            row.tap()
            let switched = app.buttons["headerLanguage"]
            XCTAssertTrue(switched.waitForExistence(timeout: 5))
            XCTAssertEqual(app.buttons["tab-settings"].label, code == "en" ? "Settings" : "Optionen")
        }
    }
}

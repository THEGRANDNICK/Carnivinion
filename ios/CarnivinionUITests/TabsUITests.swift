import XCTest

/// Opens the app and visits every tab of the fairground tab bar, with the round "Go" between them; works in any language.
final class TabsUITests: XCTestCase {
    func testAllTabsOpen() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        app.launch()
        XCTAssertTrue(app.buttons["tab-go"].waitForExistence(timeout: 10), "no Go button")
        for tab in ["kingdom", "saved", "history", "settings"] {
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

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
}

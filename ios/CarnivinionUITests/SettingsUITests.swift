import XCTest

/// The group buttons on top of Optionen scroll to their group and stay marked, the short last group too.
final class SettingsUITests: XCTestCase {
    func testGroupButtonsScrollToTheirGroup() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        app.launch()
        app.buttons["tab-settings"].tap()
        var shownButton = app.buttons["group-coll"]
        for group in ["game", "cards", "app", "coll"] {
            let button = app.buttons["group-\(group)"]
            XCTAssertTrue(button.waitForExistence(timeout: 10), "no button \(group)")
            // the bar scrolls sideways: bring the button in from the side it waits on
            if button.frame.maxX > app.frame.maxX { shownButton.swipeLeft() }
            if button.frame.minX < 0 { shownButton.swipeRight() }
            button.tap()
            expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: app.staticTexts["title-\(group)"])
            expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: button)
            waitForExpectations(timeout: 5)
            shownButton = button
        }
    }
}

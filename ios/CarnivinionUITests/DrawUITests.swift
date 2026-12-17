import XCTest

/// Walks through wheel → box toss → table once and keeps a screenshot of each step for the design check.
final class DrawUITests: XCTestCase {
    func testDrawAKingdom() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        app.launch()
        let settings = app.buttons["tab-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        keep("0-start")
        settings.tap()
        let selectAll = app.buttons["selectAll"]
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        selectAll.tap()
        keep("7-settings")
        app.buttons["tab-kingdom"].tap()
        let toWheel = app.buttons["toWheel"]   // a round starts with the boxes to tap; "Random" leads to the wheel
        if !toWheel.waitForExistence(timeout: 5) {   // a game from an earlier run is still on the table
            app.buttons["primaryAction"].tap()
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        }
        XCTAssertTrue(toWheel.waitForExistence(timeout: 5))
        keep("1a-pick-boxes")
        toWheel.tap()
        let primary = app.buttons["primaryAction"]
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        keep("1-wheel")
        primary.tap()
        sleep(2)
        keep("2-wheel-spinning")
        sleep(5)
        keep("3-box-toss")
        sleep(8)
        keep("4-table")
        app.swipeUp()
        keep("5-table-supply")
        app.swipeUp()
        keep("6-table-start-deck")
        app.buttons["tab-saved"].tap()
        keep("8-podium")
        app.buttons["tab-scan"].tap()
        keep("9-scan")
        app.buttons["tab-settings"].tap()
        app.swipeUp()
        app.swipeUp()
        keep("10-settings-scrolled")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

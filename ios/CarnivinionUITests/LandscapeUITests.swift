import XCTest

/// Turns the phone sideways and visits every tab, the scanner and every step of a round, keeping a screenshot of each (#22).
final class LandscapeUITests: XCTestCase {
    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    /// After a turn and back the tab bar is still there (the keyboard flag once stuck and hid it for good).
    func testTabBarSurvivesRotation() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 10))
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 5))
    }

    func testEveryTabSideways() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        let settings = app.buttons["tab-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let selectAll = app.buttons["selectAll"]
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        selectAll.tap()
        keep("land-settings")
        app.buttons["group-game"].tap()
        sleep(1)
        keep("land-settings-game")
        app.buttons["tab-kingdom"].tap()
        let grid = app.buttons["myBoxes"]
        let more = app.buttons["tab-more"]
        if !grid.waitForExistence(timeout: 5) {   // a game from an earlier run is still on the table
            app.buttons["tab-go"].press(forDuration: 1)   // holding Go leads back to the expansions
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        }
        XCTAssertTrue(grid.waitForExistence(timeout: 5))
        keep("land-pick-boxes")
        more.tap()
        let toWheel = app.buttons["toWheel"]
        XCTAssertTrue(toWheel.waitForExistence(timeout: 5))
        toWheel.tap()
        let primary = app.buttons["tab-go"]   // Go spins the wheel; there is no second spin button
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        XCTAssertTrue(primary.isHittable, "Go is not reachable sideways")
        keep("land-wheel")
        primary.tap()
        sleep(8)
        keep("land-box-toss")
        sleep(3)
        keep("land-box-toss-hit")
        sleep(4)
        keep("land-table")
        app.buttons["tab-more"].tap()
        let scan = app.buttons["scanItem"]
        XCTAssertTrue(scan.waitForExistence(timeout: 5))
        scan.tap()
        let close = app.buttons["closeScan"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        keep("land-scan")
        close.tap()
        app.buttons["tab-saved"].tap()
        keep("land-saved")
        // History left the tab bar: sideways it opens from "Mehr" (the Podium's stall is tested upright in TabsUITests)
        app.buttons["tab-more"].tap()
        let toHistory = app.buttons["toHistory"]
        XCTAssertTrue(toHistory.waitForExistence(timeout: 5))
        toHistory.tap()
        XCTAssertTrue(app.buttons["closeHistory"].waitForExistence(timeout: 5))
        sleep(1)
        keep("land-history")
        XCTAssertTrue(app.buttons["tab-go"].isHittable, "the Go button is not reachable sideways")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

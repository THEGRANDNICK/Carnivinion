import XCTest

/// Turns the phone sideways and visits every tab and every step of a round, keeping a screenshot of each (#22).
final class LandscapeUITests: XCTestCase {
    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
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
        app.buttons["tab-kingdom"].tap()
        let toWheel = app.buttons["toWheel"]
        if !toWheel.waitForExistence(timeout: 5) {   // a game from an earlier run is still on the table
            app.buttons["primaryAction"].tap()
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        }
        XCTAssertTrue(toWheel.waitForExistence(timeout: 5))
        keep("land-pick-boxes")
        toWheel.tap()
        let primary = app.buttons["primaryAction"]
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        XCTAssertTrue(primary.isHittable, "the spin button is not reachable sideways")
        keep("land-wheel")
        primary.tap()
        sleep(8)
        keep("land-box-toss")
        sleep(3)
        keep("land-box-toss-hit")
        sleep(4)
        keep("land-table")
        for tab in ["saved", "scan"] {
            app.buttons["tab-\(tab)"].tap()
            keep("land-\(tab)")
        }
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

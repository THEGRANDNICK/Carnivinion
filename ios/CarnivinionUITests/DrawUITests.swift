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
        let more = app.buttons["moreMenu"]   // a round starts with the boxes to tap; "Random" is in the "More" menu
        if !more.waitForExistence(timeout: 5) {   // a game from an earlier run is still on the table
            app.buttons["primaryAction"].tap()
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        }
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        keep("1a-pick-boxes")
        more.tap()
        let toWheel = app.buttons["toWheel"]
        XCTAssertTrue(toWheel.waitForExistence(timeout: 5))
        keep("1b-more-menu")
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
        app.buttons["result"].tap()
        sleep(1)
        keep("4a-result-sheet")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.swipeUp()
        keep("5-table-supply")
        app.swipeUp()
        keep("6-table-start-deck")
        app.buttons["tableMore"].tap()   // the scanner left the tab bar for the "More" menu
        let scan = app.buttons["scanItem"]
        XCTAssertTrue(scan.waitForExistence(timeout: 5))
        scan.tap()
        let close = app.buttons["closeScan"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        keep("9-scan")
        close.tap()
        app.buttons["tab-saved"].tap()
        keep("8-podium")
        app.buttons["tab-go"].tap()   // a new kingdom from wherever, from the last boxes
        let noResult = app.buttons["askResNo"]
        if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        XCTAssertTrue(app.buttons["tableMore"].waitForExistence(timeout: 5))
        keep("8a-go-table")
        app.buttons["primaryAction"].tap()   // "New kingdom": the box grid with the last boxes tapped
        if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        keep("8b-boxes-remembered")
        app.buttons["tab-settings"].tap()
        app.buttons["group-game"].tap()
        sleep(1)
        keep("10-settings-game")
        app.buttons["moreOpts"].tap()
        sleep(1)
        keep("10a-settings-more-options")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

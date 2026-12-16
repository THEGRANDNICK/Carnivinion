import XCTest

/// Walks through wheel → box toss → table once and keeps a screenshot of each step for the design check.
final class DrawUITests: XCTestCase {
    func testDrawAKingdom() {
        let app = XCUIApplication()
        app.launch()
        let tabs = app.tabBars.buttons
        XCTAssertTrue(tabs.firstMatch.waitForExistence(timeout: 10))
        tabs.element(boundBy: 3).tap()
        let selectAll = app.buttons["selectAll"]
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        selectAll.tap()
        tabs.element(boundBy: 0).tap()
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
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

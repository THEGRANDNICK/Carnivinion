import XCTest

/// Opens the app and visits every tab; works in any language.
final class TabsUITests: XCTestCase {
    func testAllFourTabsOpen() {
        let app = XCUIApplication()
        app.launch()
        let tabs = app.tabBars.buttons
        XCTAssertTrue(tabs.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(tabs.count, 4)
        for i in 0..<tabs.count {
            tabs.element(boundBy: i).tap()
            XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5), "tab \(i) shows no title")
        }
    }
}

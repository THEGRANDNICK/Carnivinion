import XCTest

/// Opens the app and visits every tab of the fairground tab bar; works in any language.
final class TabsUITests: XCTestCase {
    func testAllFourTabsOpen() {
        let app = XCUIApplication()
        app.launch()
        for tab in ["kingdom", "saved", "scan", "settings"] {
            let button = app.buttons["tab-\(tab)"]
            XCTAssertTrue(button.waitForExistence(timeout: 10), "no tab \(tab)")
            button.tap()
            if tab != "kingdom" {
                XCTAssertTrue(app.staticTexts["pageTitle"].waitForExistence(timeout: 5), "tab \(tab) shows no title")
            }
        }
    }
}

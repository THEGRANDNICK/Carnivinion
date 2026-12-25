import XCTest

/// "Describe a game" (#152): the search bar above the boxes, the questions, and the found kingdom on the table.
final class WishUITests: XCTestCase {
    func testDescribeAGame() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        app.buttons["tab-more"].tap()   // there at every step of the Kingdom tab
        let wish = app.buttons["wish"]
        XCTAssertTrue(wish.waitForExistence(timeout: 8))
        keep("wish-more")
        wish.tap()
        let next = app.buttons["wishNext"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        app.descendants(matching: .any)["wishText"].firstMatch.typeText("lots of interaction like mascarade, attacks but nice reactions")
        keep("wish-text")
        // closed by accident: the words are still there
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        XCTAssertTrue(next.waitForNonExistence(timeout: 5))
        app.buttons["tab-more"].tap()
        XCTAssertTrue(wish.waitForExistence(timeout: 5))
        wish.tap()
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        let kept = app.descendants(matching: .any)["wishText"].firstMatch.value as? String
        XCTAssertTrue(kept?.contains("mascarade") == true, "the wish is lost when the sheet closes")
        next.tap()
        let find = app.buttons["wishFind"]
        XCTAssertTrue(find.waitForExistence(timeout: 5))
        sleep(1)
        keep("wish-boxes")
        find.tap()
        let play = app.buttons["wishPlay"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        sleep(1)
        keep("wish-result")
        for _ in 0..<5 where !play.isHittable { app.swipeUp() }
        keep("wish-why")
        play.tap()
        XCTAssertTrue(app.buttons["result"].waitForExistence(timeout: 10), "the found kingdom is on the table")
        keep("wish-table")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

import XCTest

/// Walks through wheel → box toss → table once and keeps a screenshot of each step for the design check.
final class DrawUITests: XCTestCase {
    func testDrawAKingdom() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        // store-screens.yml sets the language: TEST_RUNNER_SCREEN_ARGS="-AppleLanguages (de)"
        app.launchArguments += (ProcessInfo.processInfo.environment["SCREEN_ARGS"] ?? "").split(separator: " ").map(String.init)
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
        spinToTable(app)
        scanAndGo(app)
        app.buttons["tab-settings"].tap()
        app.buttons["group-game"].tap()
        sleep(1)
        keep("10-settings-game")
        listView(app)
    }

    /// From the box grid through "More" to the wheel, then spin, box toss and the table with its result sheet.
    private func spinToTable(_ app: XCUIApplication) {
        let grid = app.buttons["myBoxes"]   // a round starts with the boxes to tap; the wheel of fortune is in "Mehr"
        let more = app.buttons["tab-more"]
        if !grid.waitForExistence(timeout: 5) {   // a game from an earlier run is still on the table
            app.buttons["tab-go"].press(forDuration: 1)   // holding Go leads back to the expansions
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        }
        XCTAssertTrue(grid.waitForExistence(timeout: 5))
        // every box is owned, so the rulebooks' kingdoms fit: the kingdom of the day hangs beside the mode sign (#88)
        XCTAssertTrue(app.buttons["dailyKingdom"].waitForExistence(timeout: 3))
        keep("1a-pick-boxes")
        more.tap()
        let toWheel = app.buttons["toWheel"]
        XCTAssertTrue(toWheel.waitForExistence(timeout: 5))
        keep("1b-more-menu")
        toWheel.tap()
        let primary = app.buttons["tab-go"]   // Go spins the wheel; there is no second spin button
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        keep("1-wheel")
        // the wheel keeps its size before, during and after the spin (#161); its hub grows and shrinks with it
        let hub = app.buttons["wheelHub"]
        var sizes: Set<CGFloat> = [hub.frame.width.rounded()]
        primary.tap()
        sleep(2)
        keep("2-wheel-spinning")
        let toss = Date().addingTimeInterval(5)
        while Date() < toss { if let now = try? hub.snapshot() { sizes.insert(now.frame.width.rounded()) } }
        XCTAssertEqual(sizes.count, 1, "the wheel changes its size: \(sizes)")
        keep("3-box-toss")
        sleep(8)
        keep("4-table")
        app.buttons["result"].tap()
        sleep(1)
        keep("4a-result-sheet")
        resultWithPlayers(app)
        if !app.buttons["result"].isHittable { closeSheet(app) }   // saving closes it; a refused save leaves it open
        XCTAssertTrue(app.buttons["result"].waitForExistence(timeout: 5) && app.buttons["result"].isHittable)
        let pile = app.buttons.matching(identifier: "tablePile").firstMatch
        XCTAssertTrue(pile.waitForExistence(timeout: 5))
        pile.tap()
        sleep(1)
        keep("4e-card-sheet")
        closeSheet(app)   // the card shrinks back into its place on the table (#114)
        sleep(1)
        keep("4f-card-closed")
        XCTAssertTrue(app.buttons["result"].waitForExistence(timeout: 5) && app.buttons["result"].isHittable)
        app.swipeUp()
        keep("5-table-supply")
        app.swipeUp()
        keep("6-table-start-deck")
    }

    /// Two players in the result sheet, one's score pad, a crown and "Save": the fame moment, if any, and later the podium.
    private func resultWithPlayers(_ app: XCUIApplication) {
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        for name in ["Ann", "Ben"] {
            field.tap()
            field.typeText(name + "\n")
        }
        sleep(1)
        keep("4b-result-players")
        let pad = app.buttons["scorePad-Ann"]   // "Count points Ann"; the crown's label ends in "Ann" too
        XCTAssertTrue(pad.waitForExistence(timeout: 5))
        pad.tap()
        sleep(1)
        keep("4c-score-pad")
        app.buttons.matching(NSPredicate(format: "label IN %@", ["Übernehmen", "Apply"])).firstMatch.tap()
        sleep(1)
        let crown = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", ": Ann")).firstMatch   // "Winner: Ann"
        if !crown.isSelected { crown.tap() }
        app.buttons.matching(NSPredicate(format: "label IN %@", ["Ergebnis speichern", "Save result"])).firstMatch.tap()
        let hooray = app.buttons.matching(NSPredicate(format: "label IN %@", ["Hurra!", "Hooray!"])).firstMatch
        if hooray.waitForExistence(timeout: 4) {
            keep("4d-fame")
            hooray.tap()
            sleep(1)
        }
    }

    /// The ✕ reads as a pop-up button on iOS 26; a drag from the sheet's top edge closes it.
    private func closeSheet(_ app: XCUIApplication) {
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        top.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
    }

    /// The scanner from the table's "More", the podium, the Go from another tab, and home to the remembered boxes.
    private func scanAndGo(_ app: XCUIApplication) {
        app.buttons["tab-more"].tap()   // the scanner is in "Mehr" in the tab bar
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
        XCTAssertTrue(app.buttons["result"].waitForExistence(timeout: 5))
        keep("8a-go-table")
        app.buttons["tab-more"].tap()   // "Mehr" on the table leads back to the box grid with the last boxes tapped
        let toBoxes = app.buttons["toBoxes"]
        XCTAssertTrue(toBoxes.waitForExistence(timeout: 5))
        toBoxes.tap()
        XCTAssertTrue(app.buttons["myBoxes"].waitForExistence(timeout: 5))
        keep("8b-boxes-remembered")
    }

    /// The list view: the playset scrolls its last line above the action bar and the Go; then back to the table.
    private func listView(_ app: XCUIApplication) {
        let view = { (names: [String]) in app.buttons.matching(NSPredicate(format: "label IN %@", names)).firstMatch }
        app.buttons["group-app"].tap()
        XCTAssertTrue(view(["Liste", "List"]).waitForExistence(timeout: 5))
        view(["Liste", "List"]).tap()
        app.buttons["tab-go"].tap()
        let noResult = app.buttons["askResNo"]
        if noResult.waitForExistence(timeout: 3) { noResult.tap() }
        sleep(2)
        keep("11-playset")
        app.swipeUp()
        app.swipeUp()
        sleep(1)
        keep("11a-playset-end")
        app.buttons["tab-settings"].tap()
        app.buttons["group-app"].tap()
        view(["Tisch", "Table"]).tap()   // the other tests use the table
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

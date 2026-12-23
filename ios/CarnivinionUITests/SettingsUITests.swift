import XCTest

/// The group buttons on top of Optionen scroll to their group and stay marked, the short last group too;
/// every group, a box sheet and the tour are kept as screenshots for the design check.
final class SettingsUITests: XCTestCase {
    func testGroupButtonsScrollToTheirGroup() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]   // the first-run tour would cover the tabs
        app.launch()
        app.buttons["tab-settings"].tap()
        var shownButton = app.buttons["group-coll"]
        for group in ["game", "cards", "app", "coll"] {
            shownButton = show(group, in: app, after: shownButton)
            expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: shownButton)
            waitForExpectations(timeout: 5)
        }
    }

    /// Each group's first screen, the game's further options, and a box's sheet from its emblem.
    func testEveryGroupOnScreen() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        app.buttons["tab-settings"].tap()
        var shownButton = app.buttons["group-coll"]
        XCTAssertTrue(shownButton.waitForExistence(timeout: 10))
        sleep(1)
        keep("s-1-collection")
        for (index, group) in ["game", "cards", "friends", "app"].enumerated() {
            shownButton = show(group, in: app, after: shownButton)
            sleep(1)
            keep("s-\(index + 2)-\(group)")
        }
        shownButton = show("game", in: app, after: shownButton)
        app.swipeUp()
        sleep(1)
        keep("s-2a-game-more")
        app.swipeUp()
        sleep(1)
        keep("s-2b-game-more-end")
        _ = show("coll", in: app, after: shownButton)
        let emblem = app.buttons["Dominion"].firstMatch   // an emblem opens its box
        XCTAssertTrue(emblem.waitForExistence(timeout: 5))
        emblem.tap()
        sleep(1)
        keep("box-sheet")
    }

    /// An invite, as the website link it is sent as, asks before it connects and names the group.
    func testInviteLinkAsksFirst() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-settings"].waitForExistence(timeout: 10))
        app.open(try XCTUnwrap(URL(string: "https://carnivinion.duckdns.org/#y=eyJyIjoib3duZXIvc2NvcmVzIiwidCI6IngifQ")))
        XCTAssertTrue(app.buttons["openLinkYes"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["openLinkYes"].label.contains("owner/scores"), "the question does not name the group")
        keep("invite-asks")
        app.buttons["cancel"].tap()
        XCTAssertTrue(app.buttons["openLinkYes"].waitForNonExistence(timeout: 5))
    }

    /// The group buttons step aside while the page scrolls down and come back on the way up.
    func testGroupButtonsHideOnTheWayDown() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        app.buttons["tab-settings"].tap()
        let button = app.buttons["group-game"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        app.swipeUp()
        XCTAssertTrue(button.waitForNonExistence(timeout: 5), "the bar stays while scrolling down")
        keep("s-1a-bar-hidden")
        app.swipeDown()
        XCTAssertTrue(button.waitForExistence(timeout: 5), "the bar does not come back")
    }

    /// The promo cards unfold in the collection, and an ⓘ opens its explanation in place.
    func testPromosAndInfoOpenInPlace() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        app.buttons["tab-settings"].tap()
        XCTAssertTrue(app.buttons["selectAll"].waitForExistence(timeout: 10))
        let fold = app.buttons["fold-promo"]
        for _ in 0..<5 where !fold.isHittable { app.swipeUp() }
        fold.tap()
        app.swipeUp()
        sleep(1)
        keep("s-1b-promos")
        let info = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Info: '")).firstMatch
        let tabBar = app.buttons["tab-settings"].frame.minY   // a row behind the tab bar counts as hittable, but the bar gets the tap
        for _ in 0..<8 where !info.isHittable || info.frame.maxY > tabBar { app.swipeUp() }
        info.tap()
        XCTAssertTrue(["Expanded", "Ausgeklappt"].contains(info.value as? String ?? ""))
        keep("s-2c-info")
    }

    /// A new card: where it comes from, then its form with a new box; saved, its box stands apart from the expansions (#146).
    func testNewCardIntoANewBox() {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        app.buttons["tab-settings"].tap()
        XCTAssertTrue(app.buttons["group-coll"].waitForExistence(timeout: 10))
        _ = show("cards", in: app, after: app.buttons["group-coll"])
        let button = { (names: [String]) in app.buttons.matching(NSPredicate(format: "label IN %@", names)).firstMatch }
        XCTAssertTrue(app.buttons["newCard"].waitForExistence(timeout: 5))
        app.buttons["newCard"].tap()
        XCTAssertTrue(app.buttons["makeHere"].waitForExistence(timeout: 5))
        sleep(1)
        keep("card-new")
        app.buttons["makeHere"].tap()
        let newBox = button(["＋ Neue Box", "＋ New box"])
        XCTAssertTrue(newBox.waitForExistence(timeout: 5))
        newBox.tap()
        let name = app.textFields.matching(NSPredicate(format: "placeholderValue IN %@", ["Name der Box", "Name of the box"])).firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Spieleabend")
        app.textFields["Name"].firstMatch.tap()
        app.typeText("Mondtor")
        sleep(1)
        keep("card-form")
        app.swipeUp()   // the keyboard goes too
        button(["Karte speichern", "Save card"]).tap()
        XCTAssertTrue(app.staticTexts["Mondtor"].firstMatch.waitForExistence(timeout: 5))
        sleep(1)
        keep("card-saved")
        button(["Schließen", "Close"]).tap()
        sleep(1)
        _ = show("coll", in: app, after: app.buttons["group-cards"])
        app.swipeUp()
        app.swipeUp()
        sleep(1)
        keep("s-1-extra-boxes")
        app.buttons["tab-kingdom"].tap()
        sleep(1)
        keep("extra-boxes")
    }

    /// "All cards" switches from the list to the pictures and back.
    func testCatalogSwitchesToPictures() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        app.buttons["tab-settings"].tap()
        XCTAssertTrue(app.buttons["group-coll"].waitForExistence(timeout: 10))
        _ = show("cards", in: app, after: app.buttons["group-coll"])
        let button = { (names: [String]) in app.buttons.matching(NSPredicate(format: "label IN %@", names)).firstMatch }
        let open = app.buttons["openCatalog"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        open.tap()
        let pictures = button(["Bilder", "Pictures"])
        XCTAssertTrue(pictures.waitForExistence(timeout: 5))
        pictures.tap()
        XCTAssertTrue(pictures.isSelected)
        sleep(1)
        keep("catalog-pictures")
        // Optionen behind the sheet has a "List" button too (the kingdom's view): the one in front is meant
        let lists = app.buttons.matching(NSPredicate(format: "label IN %@", ["Liste", "List"])).allElementsBoundByIndex
        try XCTUnwrap(lists.first { $0.isHittable }).tap()   // remembered: back to the default for the other tests
        XCTAssertFalse(pictures.isSelected)
        keep("catalog-list")
    }

    /// The tour: on the very first start it is there already, else it opens from Optionen › App.
    /// An invite opened meanwhile, as by a friend who just installed the app, waits for its end.
    func testTour() throws {
        let app = XCUIApplication()
        app.launch()
        let skip = app.buttons["tourSkip"]
        if !skip.waitForExistence(timeout: 3) {
            app.buttons["tab-settings"].tap()
            _ = show("app", in: app, after: app.buttons["group-coll"])
            app.buttons["tourAgain"].tap()
        }
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        keep("tour-1")
        app.buttons["tourNext"].tap()
        sleep(1)
        keep("tour-2")
        // a shared kingdom goes on the table and the tour goes on
        try openFromOutside("carnivinion://kingdom#c=gEAAtHSOQsA4q8lCGpN2yEfIAAA6")
        sleep(2)
        XCTAssertTrue(skip.exists, "a shared kingdom ends the tour")
        try openFromOutside("carnivinion://join#y=eyJyIjoib3duZXIvc2NvcmVzIiwidCI6IngifQ")
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        skip.tap()
        XCTAssertTrue(app.buttons["openLinkYes"].waitForExistence(timeout: 10), "the invite is lost behind the tour")
        app.buttons["cancel"].tap()
    }

    /// Through the system: `app.open` starts the app anew, without the tour opened from Optionen.
    private func openFromOutside(_ link: String) throws {
        XCUIDevice.shared.system.open(try XCTUnwrap(URL(string: link)))
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons
            .matching(NSPredicate(format: "label IN %@", ["Open", "Öffnen"])).firstMatch
        if allow.waitForExistence(timeout: 3) { allow.tap() }
    }

    /// Taps a group button; the bar scrolls sideways, so the button is brought in from the side it waits on.
    private func show(_ group: String, in app: XCUIApplication, after shownButton: XCUIElement) -> XCUIElement {
        let button = app.buttons["group-\(group)"]
        if !button.waitForExistence(timeout: 3) { app.swipeDown() }   // hidden on the way down
        XCTAssertTrue(button.waitForExistence(timeout: 10), "no button \(group)")
        if button.frame.maxX > app.frame.maxX { shownButton.swipeLeft() }
        if button.frame.minX < 0 { shownButton.swipeRight() }
        button.tap()
        return button
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

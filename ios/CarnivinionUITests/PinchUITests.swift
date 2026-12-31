import XCTest

/// Two fingers enlarge a card's picture; it springs back and nothing else happens (#155).
final class PinchUITests: XCTestCase {
    func testPinchEnlargesThePictureAndItSpringsBack() throws {
        continueAfterFailure = false
        let app = openCard()
        // the simulator has no card pictures: take one of its sample photos
        let button = { (names: [String]) in app.buttons.matching(NSPredicate(format: "label IN %@", names)).firstMatch }
        let photo = button(["Foto ▾", "Photo ▾"])
        XCTAssertTrue(photo.waitForExistence(timeout: 10), "no photo button")
        photo.tap()
        let gallery = app.buttons["fromGallery"]
        XCTAssertTrue(gallery.waitForExistence(timeout: 10), "no gallery row")
        gallery.tap()
        let sample = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo' OR label BEGINSWITH 'Foto'")).firstMatch
        XCTAssertTrue(sample.waitForExistence(timeout: 60), "no sample photos")   // the first start of the photo picker is slow
        sleep(2)
        // the picker runs in a process of its own and calls its photos "not hittable": tap the place instead
        sample.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let picture = app.descendants(matching: .any).matching(identifier: "cardPicture").firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout: 40), "the photo is not on the card")
        sleep(1)
        keep(XCUIScreen.main.screenshot(), "pinch-0-before")
        let rest = picture.frame, shown = picture.label, title = app.navigationBars.firstMatch.identifier
        let edge = CGPoint(x: 5, y: rest.midY)   // beside the picture: covered only while it is enlarged
        let paper = color(at: edge, in: XCUIScreen.main.screenshot())
        // `pinch` returns when the fingers are up, so the pictures of the pinch are taken beside it
        var during: [XCUIScreenshot] = []
        let done = expectation(description: "screenshots")
        DispatchQueue.global().async {
            for _ in 0..<12 {
                during.append(XCUIScreen.main.screenshot())
                usleep(400_000)   // 5 s in all: a slow machine starts the pinch late
            }
            done.fulfill()
        }
        picture.pinch(withScale: 3, velocity: 1)
        wait(for: [done], timeout: 30)
        for (index, shot) in during.enumerated() { keep(shot, "pinch-1-during-\(index)") }
        XCTAssertTrue(during.contains { distance(color(at: edge, in: $0), paper) > 60 }, "the picture never grew past its place")
        sleep(1)
        let after = XCUIScreen.main.screenshot()
        keep(after, "pinch-2-after")
        XCTAssertLessThan(distance(color(at: edge, in: after), paper), 20, "the picture did not spring back")
        XCTAssertEqual(picture.frame, rest)
        XCTAssertEqual(picture.label, shown, "the pinch flipped the pile")
        XCTAssertEqual(app.navigationBars.firstMatch.identifier, title, "the pinch left the card")
        // fingers that end closer together than they began close no card either: iOS takes that for "back to the table"
        picture.pinch(withScale: 0.4, velocity: -2)
        sleep(1)
        XCTAssertTrue(picture.exists, "pinching together closed the card")
        try Fingers.move(spread(app.frame.midX, app.frame.height))
        XCTAssertTrue(picture.exists, "enlarging and letting go while the fingers come together closed the card")
        var fingers = spread(app.frame.midX, app.frame.height)
        fingers[0].removeLast()   // this one lifts while the picture is large, the other moves down
        fingers[1][2] = Fingers.Step(time: 0.55, x: app.frame.midX + 100, y: 0.8 * app.frame.height)
        try Fingers.move(fingers)
        XCTAssertTrue(picture.exists, "the finger left on the screen closed the card")
        drag(app, from: rest.midY / app.frame.height, to: 0.95)
        XCTAssertTrue(picture.waitForNonExistence(timeout: 5), "pulled down by its picture the card closes")
    }

    /// Whatever the fingers do on a card, only one that pulls it down from its top closes it (#157).
    func testOnlyAPullFromTheTopClosesACard() throws {
        // the largest text, so that every card is long enough to scroll
        let app = openCard(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Schließen", "Close"])).firstMatch
        let x = app.frame.midX, height = app.frame.height
        func at(_ time: Double, _ y: Double, _ dx: Double = 0) -> Fingers.Step { Fingers.Step(time: time, x: x + dx, y: y * height) }
        let tries: [(String, [[Fingers.Step]])] = [
            ("up and down in one stroke", [[at(0, 0.5), at(0.15, 0.3), at(0.25, 0.3), at(0.35, 0.75)]]),
            ("a little up, far down", [[at(0, 0.4), at(0.1, 0.33), at(0.3, 0.85)]]),
            ("up, down and up slowly", [[at(0, 0.5), at(0.4, 0.3), at(0.8, 0.7), at(1.2, 0.4), at(1.5, 0.75)]]),
            ("scrolled, then a flick down", [[at(0, 0.6), at(0.1, 0.45)], [at(0.3, 0.35), at(0.42, 0.75)]]),
            ("two fingers spread and come together", spread(x, height)),
            ("two fingers, one lifts, one goes down",
             [[at(0, 0.4, -20), at(0.4, 0.3, -120)], [at(0, 0.42, 20), at(0.4, 0.5, 120), at(0.55, 0.8, 100)]]),
            ("two fingers together", [[at(0, 0.25, -120), at(0.2, 0.4, -20)], [at(0, 0.55, 120), at(0.2, 0.42, 20)]]),
            ("two fingers down", [[at(0, 0.3, -50), at(0.15, 0.7, -50)], [at(0, 0.32, 50), at(0.15, 0.72, 50)]]),
            ("slipped down a little, then up and down", [[at(0, 0.4), at(0.05, 0.407), at(0.2, 0.3), at(0.3, 0.3), at(0.45, 0.8)]]),
            ("slipped down a little, then two fingers together",
             [[at(0, 0.3, -100), at(0.05, 0.307, -100), at(0.15, 0.307, -100), at(0.35, 0.4, -20)], [at(0.15, 0.55, 100), at(0.35, 0.42, 20)]]),
            ("scrolled, then a flick down on the buttons", [[at(0, 0.6), at(0.1, 0.45)], [at(0.6, 0.87), at(0.75, 0.99)]])
        ]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        sleep(1)
        for (name, fingers) in tries {
            try Fingers.move(fingers)
            keep(XCUIScreen.main.screenshot(), name)
            XCTAssertEqual(app.state, .runningForeground, "the wiki link opened by: " + name)
            XCTAssertTrue(close.exists, "closed by: " + name)
            guard close.exists else { return }
            try Fingers.move(tries[0].1)   // back to the top for the next one
        }
        try Fingers.move([[at(0, 0.3), at(0.3, 0.9)]])
        XCTAssertTrue(close.waitForNonExistence(timeout: 5), "pulled down from its top the card closes")
    }

    /// The same on a card that slides up as a plain sheet; its texts still open and it swipes to the next card.
    func testACardInAPlainSheetStaysOpenToo() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"]
        app.launch()
        func button(_ names: String...) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "identifier IN %@ OR label IN %@", names, names)).firstMatch
        }
        func tap(_ button: XCUIElement, _ name: String) {
            XCTAssertTrue(button.waitForExistence(timeout: 10), "no " + name)
            for _ in 0..<8 where !button.isHittable { app.swipeUp() }
            button.tap()
        }
        tap(button("tab-more"), "More tab")
        tap(button("wish"), "wish")
        XCTAssertTrue(button("wishNext").waitForExistence(timeout: 10))
        app.descendants(matching: .any)["wishText"].firstMatch.typeText("moat")
        tap(button("wishNext"), "next")
        tap(button("wishFind"), "find")
        XCTAssertTrue(button("wishPlay").waitForExistence(timeout: 10), "no cards found")
        sleep(1)   // the page before, with the wish's own "Moat", has slid away
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Moat' OR label CONTAINS 'Burggraben'")).firstMatch, "Moat")
        let photo = button("Foto ▾", "Photo ▾")   // only a card has it
        XCTAssertTrue(photo.waitForExistence(timeout: 10), "no card")
        sleep(1)
        tap(button("Regeldetails", "Rule details"), "details")
        let rules = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'An attack card is' OR label BEGINSWITH 'Spielt ein anderer'")).firstMatch
        XCTAssertTrue(rules.waitForExistence(timeout: 5), "a tap in the card does nothing")
        let x = app.frame.midX, height = app.frame.height
        func at(_ time: Double, _ y: Double, _ dx: Double = 0) -> Fingers.Step { Fingers.Step(time: time, x: x + dx, y: y * height) }
        let swipe = [at(0, 0.4, 150), at(0.15, 0.4, -150)]
        try Fingers.move([swipe])
        keep(XCUIScreen.main.screenshot(), "plain sheet, next card")
        XCTAssertFalse(rules.exists && rules.isHittable, "the swipe did not reach the next card")
        // swiped again, and right away a little up and far down
        try Fingers.move([swipe, [at(0.4, 0.4), at(0.5, 0.33), at(0.7, 0.85)]])
        keep(XCUIScreen.main.screenshot(), "plain sheet, swiped and scrolled")
        XCTAssertTrue(photo.exists, "closed by a scroll right after the swipe")
        sleep(1)
        try Fingers.move([[at(0, 0.3), at(0.3, 0.9)]])
        XCTAssertTrue(photo.waitForNonExistence(timeout: 5), "pulled down from its top the card closes")
    }

    /// Two fingers of which one lands on the wiki link do not open it; a tap does (#157).
    func testTwoFingersOnTheLinkDoNotOpenIt() throws {
        let app = openCard()
        // iOS 27 calls it a link, iOS 26 does not
        let link = app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH 'Dominion Strategy Wiki'")).firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 10), "no link")
        for _ in 0..<5 where !link.isHittable { app.swipeUp() }
        sleep(1)
        let x = app.frame.midX, y = link.frame.midY
        func at(_ time: Double, _ dx: Double, _ dy: Double) -> Fingers.Step { Fingers.Step(time: time, x: x + dx, y: y + dy) }
        let tries: [(String, [[Fingers.Step]])] = [
            ("two fingers together", [[at(0, -60, 0), at(0.2, -20, -90)], [at(0, 60, -200), at(0.2, 20, -110)]]),
            ("a slip, then two fingers together",
             [[at(0, 60, -200), at(0.05, 60, -194), at(0.15, 60, -194), at(0.35, 20, -110)], [at(0.15, -60, 0), at(0.35, -20, -90)]]),
            ("two fingers spread", [[at(0, -20, 0), at(0.25, -120, 60)], [at(0, 20, -20), at(0.25, 120, -90)]])
        ]
        for (name, fingers) in tries {
            try Fingers.move(fingers)
            keep(XCUIScreen.main.screenshot(), name)
            XCTAssertEqual(app.state, .runningForeground, "the link opened by: " + name)
            if app.state != .runningForeground {
                app.activate()
                sleep(3)
            }
            XCTAssertTrue(link.exists, "closed by: " + name)
        }
        link.tap()
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 40), "a tap no longer opens the link")
    }

    private func spread(_ x: Double, _ height: Double) -> [[Fingers.Step]] {
        [[Fingers.Step(time: 0, x: x - 20, y: 0.32 * height), Fingers.Step(time: 0.4, x: x - 120, y: 0.25 * height),
          Fingers.Step(time: 0.55, x: x - 20, y: 0.36 * height)],
         [Fingers.Step(time: 0, x: x + 20, y: 0.34 * height), Fingers.Step(time: 0.4, x: x + 120, y: 0.42 * height),
          Fingers.Step(time: 0.6, x: x + 20, y: 0.4 * height)]]
    }

    private func drag(_ app: XCUIApplication, from start: Double, to end: Double) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: end)),
                   withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// The app with the first card of the table opened.
    private func openCard(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-noTour"] + arguments   // the first-run tour would cover the tabs
        app.launch()
        let piles = app.buttons.matching(identifier: "tablePile")
        for _ in 0..<5 where !piles.firstMatch.waitForExistence(timeout: 6) {
            app.buttons["tab-go"].tap()
            let noResult = app.buttons["askResNo"]
            if noResult.waitForExistence(timeout: 2) { noResult.tap() }
        }
        XCTAssertTrue(piles.firstMatch.waitForExistence(timeout: 10))
        sleep(2)   // the cards settle on the table
        (piles.allElementsBoundByIndex.first { $0.isHittable } ?? piles.firstMatch).tap()
        return app
    }

    private func color(at point: CGPoint, in shot: XCUIScreenshot) -> [Int] {
        var pixel = [UInt8](repeating: 0, count: 4)
        let image = shot.image
        guard let picture = image.cgImage,
              let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return [0, 0, 0] }
        context.draw(picture, in: CGRect(x: -point.x, y: point.y - image.size.height + 1, width: image.size.width, height: image.size.height))
        return pixel.prefix(3).map(Int.init)
    }

    private func distance(_ a: [Int], _ b: [Int]) -> Int { zip(a, b).map { abs($0 - $1) }.reduce(0, +) }

    private func keep(_ shot: XCUIScreenshot, _ name: String) {
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

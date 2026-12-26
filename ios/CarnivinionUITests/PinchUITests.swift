import XCTest

/// Two fingers enlarge a card's picture; it springs back and nothing else happens (#155).
final class PinchUITests: XCTestCase {
    func testPinchEnlargesThePictureAndItSpringsBack() throws {
        continueAfterFailure = false
        let app = openCard()
        // the simulator has no card pictures: take one of its sample photos
        let button = { (names: [String]) in app.buttons.matching(NSPredicate(format: "label IN %@", names)).firstMatch }
        let photo = button(["Foto ▾", "Photo ▾"])
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        photo.tap()
        let gallery = app.buttons["fromGallery"]
        XCTAssertTrue(gallery.waitForExistence(timeout: 5))
        gallery.tap()
        let sample = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo' OR label BEGINSWITH 'Foto'")).firstMatch
        XCTAssertTrue(sample.waitForExistence(timeout: 60), "no sample photos")   // the first start of the photo picker is slow
        sleep(2)
        // the picker runs in a process of its own and calls its photos "not hittable": tap the place instead
        sample.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let picture = app.descendants(matching: .any).matching(identifier: "cardPicture").firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout: 15))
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
                usleep(200_000)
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
        drag(app, from: rest.midY / app.frame.height, to: 0.95)
        XCTAssertTrue(picture.waitForNonExistence(timeout: 5), "pulled down by its picture the card closes")
    }

    /// A card scrolled down stays open when the finger goes back up and down (#157); pulled down from its top it closes.
    func testScrollingACardDoesNotCloseIt() {
        continueAfterFailure = false
        // the largest text, so that every card is long enough to scroll
        let app = openCard(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Schließen", "Close"])).firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        for _ in 0..<3 {
            drag(app, from: 0.6, to: 0.35)
            keep(XCUIScreen.main.screenshot(), "scroll-down")
            drag(app, from: 0.35, to: 0.7)
            sleep(1)
            XCTAssertTrue(close.exists, "scrolling back up closed the card")
        }
        app.pinch(withScale: 0.4, velocity: -2)   // on the text
        sleep(1)
        XCTAssertTrue(close.exists, "two fingers on the text closed the card")
        keep(XCUIScreen.main.screenshot(), "scroll-top")
        drag(app, from: 0.3, to: 0.9)
        XCTAssertTrue(close.waitForNonExistence(timeout: 5), "pulled down from its top the card closes")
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

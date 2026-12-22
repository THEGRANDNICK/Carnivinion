import XCTest
@testable import Carnivinion

/// When the group buttons in Optionen hide while the page scrolls.
final class BarHidingTests: XCTestCase {
    func testDownHidesAndUpShows() {
        let bar = BarHiding()
        bar.scrolled(to: 200)
        XCTAssertTrue(bar.hidden)
        bar.scrolled(to: 190)   // trembling is no turn
        XCTAssertTrue(bar.hidden)
        bar.scrolled(to: 170)
        XCTAssertFalse(bar.hidden)
    }

    func testTheTopAlwaysShows() {
        let bar = BarHiding()
        bar.scrolled(to: 200)
        bar.scrolled(to: 10)
        XCTAssertFalse(bar.hidden)
        bar.scrolled(to: -60)   // pulled past the top
        XCTAssertFalse(bar.hidden)
    }

    func testSpringingBackFromTheEndIsNoScrollUp() {
        let bar = BarHiding()
        bar.scrolled(to: 1080, atEnd: true)
        bar.scrolled(to: 1000, atEnd: true)
        XCTAssertTrue(bar.hidden)
        bar.scrolled(to: 970)
        XCTAssertFalse(bar.hidden)
    }

    func testAJumpToAGroupKeepsTheBar() {
        let bar = BarHiding()
        bar.show(at: 900)
        bar.scrolled(to: 910)
        XCTAssertFalse(bar.hidden)
        bar.scrolled(to: 940)
        XCTAssertTrue(bar.hidden)
    }
}

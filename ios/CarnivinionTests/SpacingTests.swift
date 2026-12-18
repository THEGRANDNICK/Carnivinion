import SwiftUI
import XCTest
@testable import Carnivinion

/// The one spacing scale of docs/DESIGN.md section 4, and the section headings it gave the panels in Optionen.
final class SpacingTests: XCTestCase {
    override func tearDown() { Lang.chosen = "" }

    func testScaleIsTheDocumentedOne() {
        XCTAssertEqual([Theme.Space.xs, Theme.Space.s, Theme.Space.m, Theme.Space.l, Theme.Space.xl, Theme.Space.xxl],
                       [4, 8, 12, 16, 24, 32])
    }

    /// Headings and hints start where a panel row's text starts: the frame, then the row's padding.
    func testHeadingsLineUpWithPanelText() {
        XCTAssertEqual(Panel<EmptyView>.textInset, Panel<EmptyView>.frame + Theme.Space.m)
    }

    /// Cards and Friends start with a section heading: right under the group title it adds no space, like Game's panel.
    func testAHeadingRightUnderTheGroupTitleAddsNoSpace() {
        XCTAssertEqual(GroupTitle(title: "", small: true, first: true).top, 0)
        XCTAssertEqual(GroupTitle(title: "", small: true).top, Theme.Space.xl)
        XCTAssertEqual(GroupTitle(title: "").top, Theme.Space.xxl)
    }

    func testFoldAndRestoreTextsInBothLanguages() {
        Lang.chosen = "de"
        XCTAssertEqual([t("expanded"), t("collapsed")], ["Ausgeklappt", "Eingeklappt"])
        XCTAssertTrue(t("syncRestoredLater", ["n": "3"]).hasPrefix("3 Ergebnisse"))
        Lang.chosen = "en"
        XCTAssertEqual([t("expanded"), t("collapsed")], ["Expanded", "Collapsed"])
        XCTAssertTrue(t("syncRestoredLater", ["n": "3"]).hasPrefix("3 results"))
    }

    func testNewHeadingsInBothLanguages() {
        Lang.chosen = "de"
        XCTAssertEqual([t("picturesT"), t("backupT")], ["Bilder", "Sicherung"])
        Lang.chosen = "en"
        XCTAssertEqual([t("picturesT"), t("backupT")], ["Pictures", "Backup"])
    }
}

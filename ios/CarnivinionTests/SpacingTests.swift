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

    func testNewHeadingsInBothLanguages() {
        Lang.chosen = "de"
        XCTAssertEqual([t("picturesT"), t("backupT")], ["Bilder", "Sicherung"])
        Lang.chosen = "en"
        XCTAssertEqual([t("picturesT"), t("backupT")], ["Pictures", "Backup"])
    }
}

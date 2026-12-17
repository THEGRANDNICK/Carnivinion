import XCTest
@testable import Carnivinion

/// The language picked in the app wins over the phone's (web `langsel`).
final class LanguageTests: XCTestCase {
    override func tearDown() { Lang.chosen = "" }

    func testPickedLanguage() {
        Lang.chosen = "de"
        XCTAssertEqual(t("navKingdom"), "Königreich")
        XCTAssertEqual(Lang.index, 1)
        Lang.chosen = "en"
        XCTAssertEqual(t("navKingdom"), "Kingdom")
        XCTAssertEqual(Lang.index, 0)
    }
}

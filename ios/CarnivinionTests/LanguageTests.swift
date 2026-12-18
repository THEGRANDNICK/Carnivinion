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

    func testCardTextKeepsItsDivider() {
        let moat = RandomizerTests.data.cards["Moat"]?.d.first ?? nil
        XCTAssertEqual(Lang.plain(moat ?? ""), "+2 Cards\n\nWhen another player plays an Attack card, you may reveal this from your hand. If you do, you are unaffected by that Attack.")
        XCTAssertEqual(Lang.plain("a<br>b<n><i>c</i>"), "a\nb\nc")
    }
}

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
        XCTAssertTrue(Lang.plain(moat ?? "").hasPrefix("+2 Cards\n\nWhen another player plays an Attack card"))
        XCTAssertEqual(Lang.plain("a<br>b<n><i>c</i>"), "a\nb\nc")
        let pasture = Lang.plain(RandomizerTests.data.cards["Pasture"]?.d.first.flatMap { $0 } ?? "")
        XCTAssertTrue(pasture.contains("\n\nWorth 1") && !pasture.contains("\n\n\n"), pasture)
    }

    /// The symbols were stripped with the other tags: "Worth 1  for every 3 Action cards" (#109).
    func testCardTextKeepsItsSymbols() {
        let cards = RandomizerTests.data.cards
        let text = { (key: String) in Lang.plain(Lang.pick(cards[key]?.d ?? [])) }
        Lang.chosen = "de"
        XCTAssertTrue(text("Vineyard").hasPrefix("Wert 1 SP für je 3 Aktionskarten"), text("Vineyard"))
        XCTAssertEqual(text("Copper"), "+1 Coin")
        XCTAssertEqual(text("Potion"), "1 Trank")
        XCTAssertTrue(text("Basilica").contains("2 SP-Marker"), text("Basilica"))
        Lang.chosen = "en"
        XCTAssertTrue(text("Vineyard").hasPrefix("Worth 1 VP for every 3 Action cards"), text("Vineyard"))
        XCTAssertEqual(text("Province"), "6 VP")
        XCTAssertEqual(text("Potion"), "1 Potion")
    }

    func testGameDatesReadNaturally() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
        let date = { (text: String) in try XCTUnwrap(ISO8601DateFormatter().date(from: text)) }
        let now = try date("2026-12-18T16:00:00+01:00")
        let text = { (when: Date, language: String) in
            GameDate.text(when, now: now, today: language == "de" ? "heute" : "today", language: language, calendar: calendar)
        }
        XCTAssertEqual(text(try date("2026-12-18T15:37:00+01:00"), "de"), "heute 15:37")
        XCTAssertEqual(text(try date("2026-12-18T15:37:00+01:00"), "en"), "today 15:37")
        XCTAssertEqual(text(try date("2026-12-11T09:05:00+01:00"), "de"), "Fr 11. Dez 09:05")
        XCTAssertEqual(text(try date("2026-12-11T21:05:00+01:00"), "en"), "Fri 11 Dec 21:05")
        XCTAssertEqual(text(try date("2025-03-01T08:00:00+01:00"), "de"), "Sa 1. März 2025 08:00")
    }
}

import XCTest
@testable import Carnivinion

/// Card names read off the table, in English or German, become the kingdom (web `liveScan`, `tsFinish`).
final class TableScanTests: XCTestCase {
    let scan = TableScan(data: RandomizerTests.data)

    func testNamesAreFoundInBothLanguagesAndInNoise() {
        XCTAssertEqual(scan.cards(in: "Dorf"), ["Village"])
        XCTAssertEqual(scan.cards(in: "GROSSER MARKT"), ["Grand Market"])
        XCTAssertEqual(scan.cards(in: "Großer Markt"), ["Grand Market"])
        XCTAssertEqual(scan.cards(in: "3 Wunschbrunnen ★"), ["Wishing Well"])
        XCTAssertEqual(scan.cards(in: "Schäfer der Hochebene"), ["Plateau Shepherds"])
        XCTAssertEqual(scan.cards(in: "+1 Karte +2 Aktionen"), [])
    }

    func testTheFoundCardsBecomeAKingdomWithItsBane() throws {
        let found = ["Village", "Smithy", "Moat", "Cellar", "Militia", "Market", "Witch", "Lookout", "Haven", "Young Witch",
                     "Wishing Well", "Alms", "Plateau Shepherds"]
        let kingdom = try XCTUnwrap(scan.kingdom(found))
        XCTAssertEqual(kingdom.supply.count, 10)
        XCTAssertEqual(kingdom.bane, "Wishing Well", "the last card of cost 2 or 3 among eleven")
        XCTAssertEqual(kingdom.landscapes, ["Alms"])
        XCTAssertEqual(kingdom.ally, "Plateau Shepherds")
        XCTAssertTrue(kingdom.boxes.contains("dominion") && kingdom.boxes.contains("adventures"))
        XCTAssertNil(scan.kingdom(["Alms"]), "no kingdom card, no kingdom")
        XCTAssertEqual(scan.sorted(["Alms", "Market", "Cellar"]), ["Cellar", "Market", "Alms"])
    }
}

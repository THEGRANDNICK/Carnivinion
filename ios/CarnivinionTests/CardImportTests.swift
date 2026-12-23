import XCTest
@testable import Carnivinion

/// Finished cards from the two card generators (web `importCards`).
final class CardImportTests: XCTestCase {
    private func drafts(_ files: [(String, String)], own: [CustomCard] = []) -> [CardDraft] {
        CardImport.drafts(files.map { file in (name: file.0, read: { Data(file.1.utf8) }) }, own: own,
                          types: RandomizerTests.data.types, points: "SP")
    }

    private let pixie = #"""
    {"format": "dominion-card", "v": 1, "title": "Pixie Market", "types": "Aktion - Attack", "cost": 4,
     "text": ["+1 Action", {"text": "+{coin:2}", "size": 90}, "---", "*Worth* {vp:1}", "> {potion}{br}**x**"], "art": {"file": "pixie-market.jpg"}}
    """#

    func testEditableFileFillsInTheCardAndTakesItsPicture() throws {
        let all = drafts([("Set/pixie-market.json", pixie), ("Set/pixie-market.jpg", "artwork"), ("Set/Pixie Market.png", "card"),
                          ("Set/.DS_Store", ""), ("set.json", #"{"format": "dominion-set"}"#)])
        XCTAssertEqual(all.count, 1)
        let draft = try XCTUnwrap(all.first)
        XCTAssertEqual(draft.card, CustomCard(id: "", n: "Pixie Market", c: "4", t: ["Action", "Attack"],
                                              d: "+1 Action\n+2 Coin\n\nWorth 1 SP\nPotion\nx"))
        XCTAssertEqual(draft.picture?(), Data("card".utf8))   // not the bare artwork
    }

    func testPictureAloneIsNamedAfterItsFile() {
        let all = drafts([("Mond_Tor.png", "a"), ("notes.txt", "b")])
        XCTAssertEqual(all.map(\.card.n), ["Mond Tor"])
        XCTAssertEqual(all.first?.card.id, "")
    }

    func testTheSameCardAgainIsReplaced() {
        let own = [CustomCard(id: "c1", n: "Pixie Market", c: "5", t: ["Night"], d: "alt", b: "Spieleabend")]
        XCTAssertEqual(drafts([("Pixie Market.png", "a")], own: own).map(\.card), own)   // only the picture is new
        let card = drafts([("pixie-market.json", pixie)], own: own).first?.card
        XCTAssertEqual(card?.id, "c1")
        XCTAssertEqual(card?.b, "Spieleabend")
        XCTAssertEqual(card?.c, "4")
    }
}

import XCTest
@testable import Carnivinion

/// File names of imported pictures and rulebooks, as the web app reads them.
final class AssetNamesTests: XCTestCase {
    static let names = AssetNames(data: CardData.load())
    var names: AssetNames { Self.names }

    func testCardPicturesByEnglishOrGermanName() {
        XCTAssertEqual(names.classify("Village.jpg"), .asset(.card, keys: ["Village"]))
        XCTAssertEqual(names.classify("cards/Dorf.png"), .asset(.card, keys: ["Village"]))
        XCTAssertEqual(names.classify("King's Court.jpg"), .asset(.card, keys: ["King's Court"]))
        XCTAssertEqual(names.classify("Koenigshof.jpg"), .asset(.card, keys: ["King's Court"]))
        XCTAssertEqual(names.classify("Königshof.JPG"), .asset(.card, keys: ["King's Court"]))
        XCTAssertEqual(names.classify("Sauna-Avanto.jpg"), .asset(.card, keys: ["Sauna - Avanto"]))
        XCTAssertEqual(names.classify("Farm.jpg"), .asset(.card, keys: ["Harem"]))
    }

    func testBundleFiles() {
        XCTAssertEqual(names.classify("rule_seaside_2nd_edition.pdf"), .asset(.rule, keys: ["rule:seaside:2"]))
        XCTAssertEqual(names.classify("rule_Dark Ages.pdf"), .asset(.rule, keys: ["rule:darkAges:1"]))
        XCTAssertEqual(names.classify("rule_intrigue_2nd_edition_update_pack.pdf"), .asset(.rule, keys: ["rule:intrigue:u"]))
        XCTAssertEqual(names.classify("cover_cornucopia_and_guilds_2nd_edition.jpg"),
                       .asset(.cover, keys: ["cover:cornucopia:2", "cover:guilds:2"]))
        XCTAssertEqual(names.classify("icon_cornucopia_and_guilds_2nd_edition.png"),
                       .asset(.icon, keys: ["icon:cornucopia:c2", "icon:guilds:c2"]))
        XCTAssertEqual(names.classify("setup_Tavern Mat.jpg"), .asset(.setup, keys: ["setup:tavernmat"]))
    }

    func testFilesNotTakenOver() {
        XCTAssertEqual(names.classify("rule_seaside.jpg"), .skip("rType"))
        XCTAssertEqual(names.classify("rule_monopoly.pdf"), .skip("rExp"))
        XCTAssertEqual(names.classify("Nobody Knows Me.jpg"), .skip("rCard"))
        XCTAssertEqual(names.classify("notes.txt"), .skip("rType"))
    }
}

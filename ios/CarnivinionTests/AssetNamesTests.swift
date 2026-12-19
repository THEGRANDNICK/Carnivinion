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
        XCTAssertEqual(names.classify("Will-o'-Wisp.jpg"), .asset(.card, keys: ["Will-o'-Wisp"]))
    }

    func testPictureOfAPilesCard() {
        XCTAssertEqual(names.classify("pack/Knights#Dame Anna.jpg"), .asset(.card, keys: ["Knights#Dame Anna"]))
        XCTAssertEqual(names.classify("Dame Anna.jpg"), .asset(.card, keys: ["Knights#Dame Anna"]))
        XCTAssertEqual(names.classify("Amphora.jpg"), .asset(.card, keys: ["Loot#Amphora"]), "a Loot card is found by its own name (#83)")
        XCTAssertEqual(names.classify("Abandoned Mine.jpg"), .asset(.card, keys: ["Ruins#Abandoned Mine"]))
        XCTAssertEqual(names.classify("Amphore.jpg"), .asset(.card, keys: ["Loot#Amphora"]), "by its German name too")
        XCTAssertEqual(names.classify("Envious - Deluded#Envious.jpg"), .asset(.card, keys: ["Envious / Deluded#Envious"]),
                       "a backup's own name comes back")
        XCTAssertEqual(names.classify("Kings-Castle.png"), .asset(.card, keys: ["Castles#King's Castle"]))
        XCTAssertEqual(names.classify("Village#Nobody.jpg"), .skip("rCard"))
        XCTAssertEqual(names.classify("Knights#Sir Nobody.jpg"), .skip("rCard"), "only a card the pile has")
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
        XCTAssertEqual(names.classify("setup_Unicorn.jpg"), .skip("rSetup"))
    }

    func testSetupPiecesTheTableKnows() {
        XCTAssertEqual(names.classify("setup_tavermat.jpg"), .asset(.setup, keys: ["setup:tavermat"]))
        XCTAssertEqual(names.classify("setup_Coin Tokens.png"), .asset(.setup, keys: ["setup:cointokens"]))
        XCTAssertEqual(names.classify("setup_wooden_cubes.jpg"), .asset(.setup, keys: ["setup:woodencubes"]))
    }

    func testZipEntriesThatAreNoAssets() {
        XCTAssertEqual(AssetNames.systemReason("pack/carnivinion-custom.json"), "")
        XCTAssertEqual(AssetNames.systemReason("carnivinion-games.json"), "")
        XCTAssertEqual(AssetNames.systemReason("__MACOSX/._Village.png"), "rSystem")
        XCTAssertEqual(AssetNames.systemReason("pack/Thumbs.db"), "rSystem")
        XCTAssertNil(AssetNames.systemReason("pack/carnivinion-Village.jpg"))
        XCTAssertNil(AssetNames.systemReason("Village.jpg"))
    }
}

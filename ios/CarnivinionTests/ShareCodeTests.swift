import XCTest
@testable import Carnivinion

/// Codes made by the website (index.html `encodeC`, `encodeQ`) must open in the app, and the app's codes on the website.
final class ShareCodeTests: XCTestCase {
    let code = ShareCode(data: RandomizerTests.data)

    private var witch: Kingdom {
        var k = Kingdom(boxes: ["dominion", "seaside"],
                        supply: ["Village", "Smithy", "Moat", "Cellar", "Militia", "Market", "Witch", "Haven", "Lookout", "Young Witch"],
                        landscapes: ["Alms"])
        k.bane = "Moat"
        k.colony = true
        k.start = "curse"
        k.mode = "cursed"
        k.players = 4
        return k
    }

    private var rising: Kingdom {
        var k = Kingdom(boxes: ["nocturne", "allies", "plunder", "risingSun"],
                        supply: ["Druid", "Bard", "Fool", "Cabin Boy", "Flagship", "Barbarian", "Ninja", "Gold Mine", "Hunter", "Sailor"],
                        landscapes: ["Cheap"])
        k.ally = "Plateau Shepherds"
        k.prophecy = "Approaching Army"
        k.army = "Witch"
        k.traits = ["Cheap": "Bard"]
        k.boons = ["The Sea's Gift", "The Sun's Gift", "The Sky's Gift"]
        k.mode = "normal"
        k.players = 2
        return k
    }

    /// Cards added later (Arcana) are numbered after the older ones, so a code shared before keeps its cards.
    func testCardsAddedLaterKeepOldCodes() {
        let old = RandomizerTests.data.cards.filter { $0.value.q == nil }.keys.sorted()
        XCTAssertEqual(Array(code.index.prefix(old.count)), old)
        XCTAssertTrue(code.index.suffix(from: old.count).contains("Lab Rats"))
    }

    func testTheSameBinaryCodeAsTheWebsite() {
        XCTAssertEqual(code.encode(witch), "gAAAtLyUIcUNpuDUshKOZZlJAVOKABVs")
        XCTAssertEqual(code.encode(rising), "gDkAFDHBiQUKhAQYHYJQVtJ5DushFBECjV0rxXaHcGIBIA")
    }

    func testWebsiteCodesOpenInTheApp() {
        XCTAssertEqual(code.decode("gAAAtLyUIcUNpuDUshKOZZlJAVOKABVs"), witch)
        XCTAssertEqual(code.decode("gDkAFDHBiQUKhAQYHYJQVtJ5DushFBECjV0rxXaHcGIBIA"), rising)
        var text = witch
        text.players = 3
        XCTAssertEqual(code.decodeText("3.0-2.ky-hw-cl-31-c8-bt-m9-93-ba-mh.a.cl-------...5.a"), text)
        let link = "https://thegrandnick.github.io/carnivinion/#q="
            + "3.b-f-e-g.5j-1d-79-2c-75-1c-d4-88-9n-gf.3b.-m9----eg-k-.je-jg-jf.3b_1d.0.0"
        var risingText = rising
        risingText.players = 3
        risingText.boxes = ["nocturne", "plunder", "allies", "risingSun"]   // the text code keeps the order
        XCTAssertEqual(code.kingdom(from: link), risingText)
        XCTAssertEqual(code.kingdom(from: "https://x.y/#c=gAAAtLyUIcUNpuDUshKOZZlJAVOKABVs&z=1"), witch)
    }

    func testBrokenCodesAreRefused() {
        XCTAssertNil(code.decode("gAAA"))
        XCTAssertNil(code.decode("not a code!"))
        XCTAssertNil(code.kingdom(from: "https://example.com/#y=abc"))
        // negative numbers in a text code are ignored, not a crash
        XCTAssertNil(code.decodeText("3.0.1-2.....0.-1")?.mode)
    }
}

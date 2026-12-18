import Testing
@testable import Carnivinion

/// A card's name is readable on its band: light text on the dark Night band, ink on the light ones (WCAG 4.5 : 1).
struct BandTextTests {
    @Test func nightBandNeedsLightText() {
        #expect(Theme.bandIsDark(["Night"]))
        #expect(Theme.bandIsDark(["Night", "Duration"]))   // the first band colour decides
    }

    @Test func lightBandsKeepInk() {
        for types in [["Action"], ["Treasure"], ["Victory"], ["Action", "Attack"], ["Duration"], []] {
            #expect(!Theme.bandIsDark(types), "\(types)")
        }
    }

    @Test func splitDarkAndLightBandsAreMixed() {
        for types in [["Night", "Duration"], ["Duration", "Night"]] { #expect(Theme.bandIsMixed(types), "\(types)") }
        for types in [["Night"], ["Duration"], ["Action", "Attack"], []] { #expect(!Theme.bandIsMixed(types), "\(types)") }
    }
}

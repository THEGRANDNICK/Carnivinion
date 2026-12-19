import Testing
@testable import Carnivinion

/// The box of a card comes from a table built once, and it is the same box the slow search found (#79).
struct BoxLookupTests {
    @Test func everyCardKeepsItsFirstBox() {
        let data = CardData.load()
        for key in data.cards.keys {
            let slow = data.boxes.first { box in box.e.values.contains { $0.contains(key) } }?.id
            #expect(data.boxID(of: key) == slow, "\(key)")
        }
        #expect(data.boxID(of: "no such card") == nil)
    }
}

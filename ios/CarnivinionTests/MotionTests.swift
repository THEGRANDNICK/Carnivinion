import SwiftUI
import Testing
@testable import Carnivinion

/// The timing and the curve of the small animations (#159).
@MainActor
struct MotionTests {
    /// Each of the first piles waits longer than the one before, and none is still waiting when the deal no longer counts as new.
    @Test func pilesLandOneAfterAnother() {
        let delays = (0..<12).map(DealtIn.delay)
        #expect(delays[0] == 0)
        #expect(zip(delays, delays.dropFirst()).allSatisfy { $0 < $1 })
        #expect(DealtIn.delay(500) < DealtIn.window)
    }

    /// Only right after a deal; a pile scrolled to late waits only for what is left, and a clock set back hides nothing.
    @Test func onlyFreshPilesLand() {
        let dealt = Date(timeIntervalSince1970: 1_000_000)
        #expect(DealtIn.isNew(dealt: dealt, now: dealt) && DealtIn.isNew(dealt: dealt, now: dealt + 0.9))
        #expect(!DealtIn.isNew(dealt: dealt, now: dealt + 1.1) && !DealtIn.isNew(dealt: dealt, now: dealt - 60))
        #expect(!DealtIn.isNew(dealt: .distantPast))
        #expect(abs(DealtIn.wait(8, dealt: dealt, now: dealt + 0.1) - 0.3) < 0.001)
        #expect(DealtIn.wait(8, dealt: dealt, now: dealt + 0.9) == 0)
    }

    /// A table that takes half a second to build does not eat up the delays: they count from its first pile.
    @Test func aSlowTableStillLandsPileByPile() {
        let landing = DealtIn.Landing(), dealt = Date(timeIntervalSince1970: 1_000_000), first = dealt + 0.6
        #expect(landing.isOpen(dealt, now: dealt + 1.5))
        #expect(landing.begin(dealt, now: first) == first && landing.begin(dealt, now: first + 0.1) == first)
        #expect(abs(DealtIn.wait(4, dealt: landing.start, now: first) - 0.2) < 0.001)
        #expect(landing.isOpen(dealt, now: first + 0.9) && !landing.isOpen(dealt, now: first + 1.1))
        #expect(landing.begin(dealt + 5, now: dealt + 5.1) == dealt + 5.1)   // the next deal starts anew
        #expect(!DealtIn.Landing().isOpen(dealt, now: dealt + 60))
    }

    /// A flight starts and ends in its place, is furthest out half way, and a spring's overshoot does not bend it again.
    @Test func aFlightBendsInItsMiddle() {
        func x(_ progress: Double) -> CGFloat { ArcPath(progress: progress, bend: 70).effectValue(size: .zero).m31 }
        #expect(abs(x(0)) < 0.001 && abs(x(1)) < 0.001 && abs(x(1.2)) < 0.001)
        #expect(abs(x(0.5) - 70) < 0.001)
        #expect(x(0.25) > 0 && x(0.25) < x(0.5) && x(0.75) < x(0.5))
    }
}

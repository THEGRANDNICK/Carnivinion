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

    /// A flight starts and ends in its place, is furthest out half way, and a spring's overshoot does not bend it again.
    @Test func aFlightBendsInItsMiddle() {
        func x(_ progress: Double) -> CGFloat { ArcPath(progress: progress, bend: 70).effectValue(size: .zero).m31 }
        #expect(abs(x(0)) < 0.001 && abs(x(1)) < 0.001 && abs(x(1.2)) < 0.001)
        #expect(abs(x(0.5) - 70) < 0.001)
        #expect(x(0.25) > 0 && x(0.25) < x(0.5) && x(0.75) < x(0.5))
    }
}

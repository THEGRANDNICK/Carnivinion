import Foundation
import Testing
@testable import Carnivinion

/// The tilt parallax behind the fairground (#20).
struct TiltTests {
    @Test func startsStillWhereverThePhoneIsHeld() {
        var tilt = Tilt()
        let shift = tilt.shift(roll: 0.7, pitch: -0.4)
        #expect(shift.x == 0 && shift.y == 0)
    }

    @Test func movesAgainstTheTiltAFewPoints() {
        var tilt = Tilt()
        _ = tilt.shift(roll: 0, pitch: 0)
        let shift = tilt.shift(roll: 0.1, pitch: -0.05)
        #expect(abs(shift.x - -4) < 0.01)
        #expect(abs(shift.y - 2) < 0.01)
    }

    @Test func neverMoreThanTheLimit() {
        var tilt = Tilt()
        _ = tilt.shift(roll: 0, pitch: 0)
        let shift = tilt.shift(roll: 1.5, pitch: -1.5)
        #expect(shift.x == -6 && shift.y == 6)
    }

    @Test func settlesBackWhileHeldStill() {
        var tilt = Tilt()
        _ = tilt.shift(roll: 0, pitch: 0)
        var shift = tilt.shift(roll: 0.1, pitch: 0)
        for _ in 0..<300 { shift = tilt.shift(roll: 0.1, pitch: 0) }
        #expect(abs(shift.x) < 0.1)
    }

    @Test func sidewaysTheAxesSwap() {
        let axes = [0, 1, -1, 2].map { turn in
            let screen = Tilt.screen(roll: 0.1, pitch: 0.2, turn: turn)
            return [screen.roll, screen.pitch]
        }
        #expect(axes == [[0.1, 0.2], [0.2, -0.1], [-0.2, 0.1], [-0.1, -0.2]])
    }
}

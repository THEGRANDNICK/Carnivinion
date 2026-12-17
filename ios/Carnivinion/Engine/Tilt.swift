import Foundation

/// The fairground's tilt parallax (#20): how many points the scene behind shifts when the phone is tilted, at most `limit`.
/// The rest position follows the way the phone is held, slowly, so the scene settles back while the phone lies still.
struct Tilt {
    var limit = 6.0
    private var rest: (roll: Double, pitch: Double)?

    /// The shift for the phone's roll and pitch (radians); the scene moves against the tilt, about 40 points per radian.
    mutating func shift(roll: Double, pitch: Double) -> (x: Double, y: Double) {
        let base = rest ?? (roll, pitch)
        rest = (base.roll + (roll - base.roll) * 0.02, base.pitch + (pitch - base.pitch) * 0.02)
        return (clamp(-(roll - base.roll) * 40), clamp(-(pitch - base.pitch) * 40))
    }

    /// Roll and pitch as the screen sees them: held sideways, the phone's axes swap. `turn` is the screen's quarter turns
    /// from portrait: 1 landscape with the home side right, -1 with it left, 2 upside down.
    static func screen(roll: Double, pitch: Double, turn: Int) -> (roll: Double, pitch: Double) {
        switch turn {
        case 1: return (pitch, -roll)
        case -1: return (-pitch, roll)
        case 2: return (-roll, -pitch)
        default: return (roll, pitch)
        }
    }

    private func clamp(_ value: Double) -> Double { min(limit, max(-limit, value)) }
}

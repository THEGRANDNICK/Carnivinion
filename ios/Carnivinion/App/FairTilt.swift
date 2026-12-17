import CoreMotion
import SwiftUI
import UIKit

/// Reads the phone's tilt while the fairground is on screen and the app in front, for the scene's few points of depth (#20).
/// One for the whole app, so only one motion manager ever runs.
@MainActor @Observable final class FairTilt {
    static let shared = FairTilt()

    private(set) var shift = CGSize.zero
    @ObservationIgnored private let motion = CMMotionManager()
    @ObservationIgnored private var tilt = Tilt()
    /// The screen's quarter turns from portrait the rest position belongs to.
    @ObservationIgnored private var turn = 0

    private init() {}

    /// Starts or stops the motion updates; stopped, the scene stands where it belongs.
    func run(_ on: Bool) {
        guard motion.isDeviceMotionAvailable, on != motion.isDeviceMotionActive else { return }
        guard on else {
            motion.stopDeviceMotionUpdates()
            tilt = Tilt()
            shift = .zero
            return
        }
        motion.deviceMotionUpdateInterval = 1 / 15
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let roll = data?.attitude.roll, let pitch = data?.attitude.pitch else { return }
            MainActor.assumeIsolated { self?.update(roll: roll, pitch: pitch) }
        }
    }

    private func update(roll: Double, pitch: Double) {
        let turn = Self.screenTurn
        if turn != self.turn {   // turned sideways: the axes swap, the scene starts still again
            self.turn = turn
            tilt = Tilt()
        }
        let axes = Tilt.screen(roll: roll, pitch: pitch, turn: turn)
        let moved = tilt.shift(roll: axes.roll, pitch: axes.pitch)
        // a change below a tenth of a point is not seen; it would only redraw the scene
        guard abs(moved.x - shift.width) >= 0.1 || abs(moved.y - shift.height) >= 0.1 else { return }
        shift = CGSize(width: moved.x, height: moved.y)
    }

    /// The screen's quarter turns from portrait (see `Tilt.screen`).
    private static var screenTurn: Int {
        let scene = UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive } as? UIWindowScene
        switch scene?.effectiveGeometry.interfaceOrientation {
        case .landscapeRight: return 1
        case .landscapeLeft: return -1
        case .portraitUpsideDown: return 2
        default: return 0
        }
    }
}

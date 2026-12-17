import CoreMotion
import SwiftUI

/// Reads the phone's tilt while the fairground is on screen and the app in front, for the scene's few points of depth (#20).
@MainActor @Observable final class FairTilt {
    private(set) var shift = CGSize.zero
    @ObservationIgnored private let motion = CMMotionManager()
    @ObservationIgnored private var tilt = Tilt()

    /// Starts or stops the motion updates; stopped, the scene stands where it belongs.
    func run(_ on: Bool) {
        guard motion.isDeviceMotionAvailable, on != motion.isDeviceMotionActive else { return }
        guard on else {
            motion.stopDeviceMotionUpdates()
            tilt = Tilt()
            shift = .zero
            return
        }
        motion.deviceMotionUpdateInterval = 1 / 30
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let roll = data?.attitude.roll, let pitch = data?.attitude.pitch else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                let moved = self.tilt.shift(roll: roll, pitch: pitch)
                self.shift = CGSize(width: moved.x, height: moved.y)
            }
        }
    }
}

import SwiftUI
import UIKit

/// Lies behind a card's picture: two fingers lift it off the sheet, larger and following them, and it springs back
/// as soon as one lets go. UIKit, because the lifted picture lies over the whole screen, past the sheet's edges.
struct PinchPeek: UIViewRepresentable {
    let image: UIImage
    /// While lifted, the sheet hides its own picture.
    @Binding var lifted: Bool

    func makeUIView(context: Context) -> Area {
        let area = Area()
        area.isUserInteractionEnabled = false
        return area
    }

    func updateUIView(_ area: Area, context: Context) { area.peek = self }

    final class Area: UIView, UIGestureRecognizerDelegate {
        var peek: PinchPeek?
        private(set) var floating: UIImageView?
        private var origin = CGPoint.zero
        /// Where the fingers are and how fast: points sideways and down, and the enlargement in points of the picture's size.
        private var track = Track()
        private struct Track {
            var at = SIMD3<Double>.zero
            var speed = SIMD3<Double>.zero
            var time = CACurrentMediaTime()
        }
        /// The gestures around the picture, off until the fingers are done.
        private var silenced: [UIGestureRecognizer] = []
        private lazy var pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched))

        override func didMoveToWindow() {
            super.didMoveToWindow()
            pinch.view?.removeGestureRecognizer(pinch)
            drop()
            guard window != nil else { return }
            var parent = superview
            while let view = parent, !(view is UIScrollView) { parent = view.superview }
            pinch.delegate = self
            parent?.addGestureRecognizer(pinch)
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            bounds.contains(touch.location(in: self))
        }

        /// A scroll that began with the first finger must not keep the pinch from starting; `lift` ends it.
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        @objc private func pinched() { follow(pinch) }

        func follow(_ pinch: UIPinchGestureRecognizer) {
            switch pinch.state {
            case .began: lift(at: pinch.location(in: window))
            case .changed where pinch.numberOfTouches < 2:
                settle()
                pinch.isEnabled = false   // over: putting the finger back starts a new pinch
                pinch.isEnabled = true
            case .changed:
                let now = pinch.location(in: window), scale = Self.resist(pinch.scale)
                follow(SIMD3(Double(now.x - origin.x), Double(now.y - origin.y), Double((scale - 1) * bounds.width)))
                floating?.transform = CGAffineTransform(translationX: now.x - origin.x, y: now.y - origin.y).scaledBy(x: scale, y: scale)
            case .ended, .cancelled, .failed: settle()
            default: break
            }
        }

        private func follow(_ now: SIMD3<Double>) {
            let time = CACurrentMediaTime(), passed = time - track.time
            guard passed > 0.001 else { return }
            track = Track(at: now, speed: (now - track.at) / passed * 0.6 + track.speed * 0.4, time: time)
        }

        /// Rubber banding: past four times, or below its own size, the picture gives way less and less.
        nonisolated static func resist(_ scale: CGFloat) -> CGFloat {
            func give(_ over: CGFloat, room: CGFloat) -> CGFloat { room * (1 - 1 / (over * 0.55 / room + 1)) }
            return scale > 4 ? 4 + give(scale - 4, room: 1) : scale < 1 ? 1 - give(1 - scale, room: 0.15) : scale
        }

        /// The spring's first speed: the fingers' speed towards the picture's place, as a share of the way back per second.
        nonisolated static func pace(at: SIMD3<Double>, speed: SIMD3<Double>) -> Double {
            let way = (at * at).sum()
            return way < 100 ? 0 : min(12, max(-3, -(speed * at).sum() / way))
        }

        private func lift(at point: CGPoint) {
            drop()
            guard let window, let peek else { return }
            // scrolling, turning to the next card, pulling the sheet down and the tap that flips a pile all stop here
            var parent = superview
            while let view = parent, view !== window {
                for other in view.gestureRecognizers ?? [] where other !== pinch && other.isEnabled && !(other is CloseGuard.Hold) {
                    other.isEnabled = false
                    silenced.append(other)
                }
                parent = view.superview
            }
            let picture = UIImageView(image: peek.image)
            let frame = convert(bounds, to: window)
            picture.layer.cornerRadius = 10
            picture.clipsToBounds = true
            // it grows out of the point between the fingers
            picture.layer.anchorPoint = CGPoint(x: (point.x - frame.minX) / frame.width, y: (point.y - frame.minY) / frame.height)
            picture.frame = frame
            window.addSubview(picture)
            (floating, origin) = (picture, point)
            track = Track()
            peek.lifted = true
        }

        /// Back to where the sheet's own picture is now: a scroll the pinch cut short may have moved it.
        private func settle() {
            wake()
            guard let picture = floating else { return }
            floating = nil
            let home = {
                picture.transform = .identity
                if let window = self.window { picture.frame = self.convert(self.bounds, to: window) }
            }
            if UIAccessibility.isReduceMotionEnabled {
                UIView.animate(withDuration: 0.25, delay: 0, options: .curveEaseOut, animations: home) { _ in self.remove(picture) }
            } else {
                // fingers that rested before letting go give it no speed
                let pace = CACurrentMediaTime() - track.time > 0.1 ? 0 : Self.pace(at: track.at, speed: track.speed)
                UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: pace,
                               animations: home) { _ in self.remove(picture) }
            }
        }

        private func wake() {
            for other in silenced { other.isEnabled = true }
            silenced = []
        }

        private func drop() {
            wake()
            guard let picture = floating else { return }
            floating = nil
            remove(picture)
        }

        /// The sheet's own picture is back before the lifted one goes, so nothing flickers.
        private func remove(_ picture: UIView) {
            if floating == nil { peek?.lifted = false }   // else a new pinch already holds it
            DispatchQueue.main.async { picture.removeFromSuperview() }
        }
    }
}

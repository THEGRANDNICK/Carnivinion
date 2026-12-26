import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Lies behind a card's text. The zoom transition (#114) closes the card view by a pull down or a pinch, also in the
/// middle of a scrolled card. This holds those gestures back unless one finger pulls the card down from its top.
struct CloseGuard: UIViewRepresentable {
    func makeUIView(context: Context) -> Area {
        let area = Area()
        area.isUserInteractionEnabled = false
        return area
    }

    func updateUIView(_ area: Area, context: Context) {}

    final class Area: UIView, UIGestureRecognizerDelegate {
        private let hold = Hold()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            hold.view?.removeGestureRecognizer(hold)
            guard window != nil else { return }
            var parent = superview
            while let view = parent, !(view is UIScrollView) { parent = view.superview }
            hold.delegate = self
            hold.cancelsTouchesInView = false
            hold.delaysTouchesEnded = false
            parent?.addGestureRecognizer(hold)
        }

        /// The gestures on the views around the scroll view wait: those that close the card view, but no scrolling.
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            Hold.log("asked: \(type(of: other)) \(other.name ?? "-") on \(other.view.map { String(describing: type(of: $0)) } ?? "-")")
            guard let inner = gesture.view, let outer = other.view else { return false }
            return outer !== inner && inner.isDescendant(of: outer) && !(outer is UIScrollView)
        }
    }

    /// While it is undecided the closing gestures wait. A pull down from the top makes it fail and lets them start; a drag
    /// in a scrolled card or a second finger makes it recognize, which ends them for this touch. It does nothing itself.
    final class Hold: UIGestureRecognizer {
        private var start: CGPoint?
        private var holds = false

        static func log(_ text: String) {
            let url = URL(fileURLWithPath: "/tmp/gestures.log")
            let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            try? (old + text + "\n").write(to: url, atomically: true, encoding: .utf8)
        }

        func dump(_ event: String, all: Bool = false) {
            var parent: UIView? = view, lines: [String] = []
            while let place = parent {
                for other in place.gestureRecognizers ?? [] where all || other.state != .possible {
                    lines.append("  \(type(of: place)) \(type(of: other)) \(other.name ?? "-") state \(other.state.rawValue) on \(other.isEnabled)"
                        + (all ? " delegate \(other.delegate.map { String(describing: type(of: $0)) } ?? "-")" : ""))
                }
                parent = place.superview
            }
            Self.log(([event + " hold \(state.rawValue) holds \(holds)"] + lines).joined(separator: "\n"))
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            dump("began", all: start == nil)
            defer { dump("began after") }
            if start == nil, let scroll = view as? UIScrollView {
                start = touches.first?.location(in: nil)
                // at rest at the top; a bounce past it is still scrolling
                holds = abs(scroll.contentOffset.y + scroll.adjustedContentInset.top) > 1
            }
            let fingers = event.allTouches?.filter { $0.phase != .ended && $0.phase != .cancelled }.count ?? 1
            if fingers > 1, state == .possible { state = .began }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            defer { dump("moved") }
            guard state == .possible, let start, let now = touches.first?.location(in: nil) else { return }
            let x = now.x - start.x, y = now.y - start.y
            if !holds, hypot(x, y) > 4 {
                if y > abs(x) { state = .failed } else { holds = true }
            }
            if holds, hypot(x, y) > 10 { state = .began }   // less is still a tap
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            defer { dump("ended") }
            if touches.count >= numberOfTouches { state = state == .possible ? .failed : .ended }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            state = state == .possible ? .failed : .cancelled
        }

        override func reset() {
            super.reset()
            (start, holds) = (nil, false)
        }

        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    }
}

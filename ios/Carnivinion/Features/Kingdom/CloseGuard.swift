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

    /// The gestures around a scroll view that must wait for one inside it: those that close the view, but no scrolling.
    static func waits(_ other: UIGestureRecognizer, for gesture: UIGestureRecognizer) -> Bool {
        guard let inner = gesture.view, let outer = other.view else { return false }
        return outer !== inner && inner.isDescendant(of: outer) && !(outer is UIScrollView)
    }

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

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            CloseGuard.waits(other, for: gesture)
        }
    }

    /// Never recognizes anything: while it is undecided the closing gestures wait, once it fails they may start.
    final class Hold: UIGestureRecognizer {
        private var start: CGPoint?
        private var holds = false

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if start == nil, let scroll = view as? UIScrollView {
                start = touches.first?.location(in: nil)
                holds = scroll.contentOffset.y > 1 - scroll.adjustedContentInset.top
            }
            if numberOfTouches > 1 { holds = true }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard !holds, let start, let now = touches.first?.location(in: nil) else { return }
            let x = now.x - start.x, y = now.y - start.y
            guard hypot(x, y) > 4 else { return }
            if y > 0 || abs(x) > abs(y) { state = .failed } else { holds = true }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            if touches.count >= numberOfTouches { state = .failed }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }

        override func reset() {
            super.reset()
            (start, holds) = (nil, false)
        }

        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    }
}

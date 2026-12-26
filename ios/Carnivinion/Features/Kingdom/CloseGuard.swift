import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Lies behind a card's text. Two things of iOS close the card view while someone only scrolls or enlarges: the zoom
/// transition's own pull and pinch (#114), and the sheet, which a scroll past the top drags along. This holds both back
/// unless one finger pulls the card down from its top.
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
            hold.scroll = parent as? UIScrollView
            // on the whole page, so that the buttons under the text count too
            var next: UIResponder? = parent
            while let responder = next, !(responder is UIViewController) { next = responder.next }
            hold.delegate = self
            hold.cancelsTouchesInView = false
            hold.delaysTouchesEnded = false
            (next as? UIViewController)?.view.addGestureRecognizer(hold)
        }

        /// The gestures on the views around the scroll view wait: those that close the card view, but no scrolling.
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard let inner = gesture.view, let outer = other.view else { return false }
            return outer !== inner && inner.isDescendant(of: outer) && !(outer is UIScrollView)
        }
    }

    /// While it is undecided the closing gestures wait. A pull down from the top makes it fail and lets them start; a drag
    /// in a scrolled card or a second finger makes it recognize, which ends them and keeps the sheet open for this touch.
    final class Hold: UIGestureRecognizer {
        weak var scroll: UIScrollView?
        private weak var sheet: UIViewController?
        private static var count = 0   // of all cards: they lie side by side in one sheet
        private var start: CGPoint?
        private var holds = false

        private func keepOpen(_ open: Bool) {
            var next: UIResponder? = view
            while let responder = next, !(responder is UIViewController) { next = responder.next }
            sheet = next as? UIViewController
            while let parent = sheet?.parent { sheet = parent }
            sheet?.isModalInPresentation = open
        }

        private func recognize() {
            Hold.count += 1
            keepOpen(true)
            state = .began
        }

        /// Two fingers press nothing: a link or button under one of them lets go (off and on again ends its touch).
        private func release(_ event: UIEvent) {
            guard let view else { return }
            let gestures = Set((event.allTouches ?? []).flatMap { $0.gestureRecognizers ?? [] })
            for other in gestures where other !== self && other.isEnabled && other.view?.isDescendant(of: view) == true
                && !(other is UIPanGestureRecognizer) && !(other is UIPinchGestureRecognizer) {
                other.isEnabled = false
                other.isEnabled = true
            }
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if start == nil, let scroll {
                start = touches.first?.location(in: nil)
                // at rest at the top; a bounce past it is still scrolling
                holds = abs(scroll.contentOffset.y + scroll.adjustedContentInset.top) > 1
            }
            let fingers = event.allTouches?.filter { $0.phase != .ended && $0.phase != .cancelled }.count ?? 1
            if fingers > 1, state == .possible {
                release(event)
                recognize()
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard state == .possible, let start, let now = touches.first?.location(in: nil) else { return }
            let x = now.x - start.x, y = now.y - start.y
            guard hypot(x, y) > 10 else { return }   // less is still a tap, or a finger that slipped
            if holds || y <= abs(x) { return recognize() }
            keepOpen(false)
            state = .failed
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            if touches.count >= numberOfTouches { state = state == .possible ? .failed : .ended }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            state = state == .possible ? .failed : .cancelled
        }

        override func reset() {
            super.reset()
            (start, holds) = (nil, false)
            // the sheet decides at the end of the touch whether to close; after that its title bar may pull it down again
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak sheet, count = Hold.count] in
                if count == Hold.count { sheet?.isModalInPresentation = false }
            }
        }

        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    }
}

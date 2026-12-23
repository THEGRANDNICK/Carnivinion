import SwiftUI
import UIKit

/// Lies behind the card picker: a sideways slide selects like in Photos, any other drag scrolls the page as before.
/// UIKit, because SwiftUI's own drag gesture cannot leave the vertical drags to the scroll view.
struct SlideSelect: UIViewRepresentable {
    /// The card at a point of this view.
    let hit: (CGPoint) -> Int?
    let start: (Int) -> Void
    let move: (Int) -> Void
    let end: () -> Void

    func makeUIView(context: Context) -> Area {
        let area = Area()
        area.isUserInteractionEnabled = false
        return area
    }

    func updateUIView(_ area: Area, context: Context) { area.slide = self }

    final class Area: UIView, UIGestureRecognizerDelegate {
        var slide: SlideSelect?
        private lazy var pan = UIPanGestureRecognizer(target: self, action: #selector(panned))

        override func didMoveToWindow() {
            super.didMoveToWindow()
            pan.view?.removeGestureRecognizer(pan)
            guard window != nil else { return }
            var parent = superview
            while let view = parent, !(view is UIScrollView) { parent = view.superview }
            guard let scroll = parent as? UIScrollView else { return }
            pan.delegate = self
            pan.maximumNumberOfTouches = 1
            scroll.addGestureRecognizer(pan)
            scroll.panGestureRecognizer.require(toFail: pan)
        }

        /// The card the finger came down on.
        private var origin: Int? {
            let point = pan.location(in: self), moved = pan.translation(in: self)
            return slide?.hit(CGPoint(x: point.x - moved.x, y: point.y - moved.y))
        }

        override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            let speed = pan.velocity(in: self)
            return !PileMenu.held && abs(speed.x) > abs(speed.y) && origin != nil
        }

        @objc private func panned() {
            switch pan.state {
            case .began: if let origin { slide?.start(origin) }
            case .changed: if let card = slide?.hit(pan.location(in: self)) { slide?.move(card) }
            case .ended, .cancelled, .failed: slide?.end()
            default: break
            }
        }
    }
}

/// Where a section's grid lies and which cards are in it. Every card of a grid has one size, so the card under the
/// finger is counted out, also in the gaps and for cards the lazy grid has not drawn.
struct PickGrid {
    let first: Int
    let count: Int
    let columns: Int

    /// The number of the card at a point of the grid, `nil` outside it and past the last card.
    func card(at point: CGPoint, in frame: CGRect, gap: CGSize) -> Int? {
        guard frame.contains(point) else { return nil }
        let rows = (count + columns - 1) / columns
        let column = Int((point.x - frame.minX) / ((frame.width + gap.width) / CGFloat(columns)))
        let row = Int((point.y - frame.minY) / ((frame.height + gap.height) / CGFloat(rows)))
        let index = row * columns + min(column, columns - 1)
        return index < count ? first + index : nil
    }

    struct Key: PreferenceKey {
        static let defaultValue: [(PickGrid, Anchor<CGRect>)] = []
        static func reduce(value: inout [(PickGrid, Anchor<CGRect>)], nextValue: () -> [(PickGrid, Anchor<CGRect>)]) {
            value += nextValue()
        }
    }
}

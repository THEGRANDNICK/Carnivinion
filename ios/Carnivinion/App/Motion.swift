import SwiftUI

// The app's small animations (#159, #161, docs/DESIGN.md section 13). Each one stands still, or only fades, with Reduce Motion.

/// Stagger: a freshly dealt pile lands on the table a moment after the one before it. A pile that comes later
/// (scrolled to, replaced, the table opened again) is simply there.
struct DealtIn: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let index: Int
    let dealt: Date
    let landing: Landing
    @State private var landed = false

    /// When the first pile of a deal was on screen. A table built for the first time can take half a second, so the
    /// delays count from here, not from the deal.
    @MainActor final class Landing {
        private var dealt: Date?
        private(set) var start = Date.distantPast

        /// The first pile of a deal starts it; the others get its time.
        func begin(_ dealt: Date, now: Date = .now) -> Date {
            if self.dealt != dealt { (self.dealt, start) = (dealt, now) }
            return start
        }

        /// Whether a pile of this deal that is just built still lands; the first one may come late.
        func isOpen(_ dealt: Date, now: Date = .now) -> Bool {
            self.dealt == dealt ? DealtIn.isNew(dealt: start, now: now) : (0..<3).contains(now.timeIntervalSince(dealt))
        }
    }

    /// How long after the first pile a new one still counts as dealt.
    static let window = 1.0
    static func delay(_ index: Int) -> Double { Double(min(index, 12)) * 0.05 }
    static func isNew(dealt: Date, now: Date = .now) -> Bool { (0..<window).contains(now.timeIntervalSince(dealt)) }
    /// What is left of the pile's delay: counted from the first pile, so a pile scrolled to late does not wait again.
    static func wait(_ index: Int, dealt: Date, now: Date = .now) -> Double { max(0, delay(index) - now.timeIntervalSince(dealt)) }

    func body(content: Content) -> some View {
        let waiting = !landed && !reduceMotion && landing.isOpen(dealt)
        content
            .opacity(waiting ? 0 : 1)
            .scaleEffect(waiting ? 0.85 : 1)
            .offset(y: waiting ? 36 : 0)
            .onAppear {
                // a moment later, so the time it took to build the table is not taken off the delays
                Task { @MainActor in
                    let wait = Self.wait(index, dealt: landing.begin(dealt))
                    withAnimation(.spring(duration: 0.45, bounce: 0.3).delay(wait)) { landed = true }
                }
            }
    }
}

/// Arc path: bends a flight sideways, most in its middle, so it runs in a curve instead of a straight line.
struct ArcPath: GeometryEffect {
    /// 0 at the start of the flight, 1 at its end.
    var progress: Double
    var bend: CGFloat = 70

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: bend * sin(.pi * min(1, max(0, progress))), y: 0))
    }

    /// For a view that flies in with `matchedGeometryEffect`.
    static let flight = AnyTransition.asymmetric(insertion: .modifier(active: ArcPath(progress: 0), identity: ArcPath(progress: 1)),
                                                 removal: .identity)
}

/// The same curve for a part of a new view, where a transition would bend the whole of it.
struct ArcIn: ViewModifier {
    let on: Bool
    @State private var arrived = false

    func body(content: Content) -> some View {
        content
            .modifier(ArcPath(progress: arrived || !on ? 1 : 0))
            .animation(.easeInOut(duration: 0.45), value: arrived)
            .onAppear { arrived = true }
    }
}

/// Shake on error: short and sideways, each time `count` goes up.
struct Shakes: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let count: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : count) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            CubicKeyframe(-9, duration: 0.06)
            CubicKeyframe(8, duration: 0.08)
            CubicKeyframe(-5, duration: 0.08)
            CubicKeyframe(3, duration: 0.07)
            CubicKeyframe(0, duration: 0.06)
        }
    }
}

extension AnyTransition {
    /// Scale from 0.97: grows in slightly while it fades in.
    static let popUp = AnyTransition.opacity.combined(with: .scale(scale: 0.97))
}

/// Odometer: a number rolls up or down to its new value.
struct Rolling: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Double

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .identity : .numericText(value: value))
            .animation(reduceMotion ? nil : .spring(duration: 0.5), value: value)
    }
}

extension View {
    func rolls(_ value: Double) -> some View { modifier(Rolling(value: value)) }
    func shakes(_ count: Int) -> some View { modifier(Shakes(count: count)) }
}

/// Icon swap: the old icon blurs into the new one.
struct IconSwap<Value: Hashable, Icon: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Value
    @ViewBuilder let icon: (Value) -> Icon

    var body: some View {
        ZStack {
            icon(value).id(value).transition(reduceMotion ? .opacity : AnyTransition(.blurReplace))
        }
        .animation(.easeOut(duration: 0.25), value: value)
    }
}

/// The favourite's star, empty or filled.
struct StarIcon: View {
    let on: Bool

    var body: some View {
        IconSwap(value: on) { Image(systemName: $0 ? "star.fill" : "star").accessibilityHidden(true) }
    }
}

/// Ring to checkbox: the ring fills, then draws its tick.
struct TickRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let on: Bool
    var size: CGFloat = 20
    var colour = Theme.green

    var body: some View {
        ZStack {
            Circle().strokeBorder(on ? colour : Theme.muted.opacity(0.7), lineWidth: 1.5)
            Circle().fill(colour).scaleEffect(on ? 1 : 0.01).opacity(on ? 1 : 0)
                .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.35), value: on)
            Tick().trim(from: 0, to: on ? 1 : 0)
                .stroke(.white, style: StrokeStyle(lineWidth: size * 0.12, lineCap: .round, lineJoin: .round))
                .padding(size * 0.27)
                .animation(reduceMotion ? nil : on ? .easeOut(duration: 0.2).delay(0.15) : .easeOut(duration: 0.1), value: on)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private struct Tick: Shape {
        func path(in rect: CGRect) -> Path {
            Path {
                $0.addLines([CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.minX + rect.width * 0.36, y: rect.maxY * 0.92),
                             CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.12)])
            }
        }
    }
}

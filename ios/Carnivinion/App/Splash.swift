import SwiftUI

/// The start: the system launch screen (`UILaunchScreen`) shows the app icon's crown (`LaunchLogo`) on the evening sky, a
/// little above the middle: the picture has room for the name below, so crown and name together are centred. This view
/// takes over with the crown on exactly the same spot, so nothing jumps. A soft light sweeps over it, the name fades in
/// below and the version at the bottom, then everything fades into the fairground. Nothing moves; with Reduce Motion only
/// the fades stay.
struct SplashView: View {
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @State var named = false   // set by the test, which looks at the finished picture
    @State private var shine: CGFloat = -1
    @State private var gone = false

    var body: some View {
        ZStack {
            Color("LaunchBackground")
            Image("LaunchLogo")
                .overlay(alignment: .top) {
                    if !still {
                        LinearGradient(colors: [.clear, .white.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 50, height: 180)   // taller than the crown, so the streak reaches its edges
                            .rotationEffect(.degrees(20))
                            .offset(x: shine * 110, y: -24)
                            .blendMode(.plusLighter)
                            .mask(alignment: .top) { Image("LaunchLogo") }
                    }
                }
                .overlay(alignment: .bottom) {
                    Text(verbatim: "Carnivinion")
                        .font(.fair(46))
                        .foregroundStyle(Theme.redText)
                        .fixedSize()
                        .opacity(named ? 1 : 0)
                        .alignmentGuide(.bottom) { $0[.lastTextBaseline] + 13 }   // as far from the bottom as the crown from the top
                }
            // small and quiet; "(beta)" goes with the first App Store release (owner 2026-12-23)
            Text(verbatim: "v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?") (beta)")
                .font(.text(13))
                .foregroundStyle(Theme.muted.opacity(0.7))
                .opacity(named ? 1 : 0)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 44)   // above the home indicator
        }
        .dynamicTypeSize(.large)   // one size, like the crown: name and crown stay centred, the version small
        .opacity(gone ? 0 : 1)
        .ignoresSafeArea()   // centred on the whole screen, like the launch screen
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            await Self.settled()
            withAnimation(.easeInOut(duration: 0.5)) { named = true }
            withAnimation(.easeInOut(duration: 0.8)) { shine = 1 }
            try? await Task.sleep(for: .milliseconds(1100))
            withAnimation(.easeInOut(duration: 0.5)) { gone = true }   // faded here: a removal transition in an overlay can cut
            try? await Task.sleep(for: .milliseconds(500))
            done()
        }
    }

    /// The fairground behind is built while the splash looks just like the launch screen; that work holds the main
    /// thread for a moment, and an animation started then would stall and skip. So the splash waits, without moving,
    /// until a few short sleeps in a row come back on time (at most 3 s).
    static func settled() async {
        let clock = ContinuousClock()
        var calm = 0
        let end = clock.now + .seconds(3)
        while calm < 3, clock.now < end {
            let start = clock.now
            try? await Task.sleep(for: .milliseconds(30))
            calm = clock.now - start < .milliseconds(60) ? calm + 1 : 0
        }
    }
}

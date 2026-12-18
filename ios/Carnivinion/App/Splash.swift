import SwiftUI

/// The start: the crown from the launch screen on the evening sky, it hops once, the name comes up, then it fades
/// into the fairground. Under a second; the system launch screen (`UILaunchScreen`) shows the same crown before it.
struct SplashView: View {
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var up = false

    var body: some View {
        ZStack {
            Color("LaunchBackground").ignoresSafeArea()
            VStack(spacing: 18) {
                Image("Splash")
                    .scaleEffect(up && !still ? 1.12 : 1)
                    .offset(y: up && !still ? -10 : 0)
                Text(verbatim: "Carnivinion")
                    .font(.fair(46))
                    .foregroundStyle(Theme.redText)
                    .shadow(color: .black.opacity(0.2), radius: 1, y: 2)
                    .opacity(up ? 1 : 0)
                    .offset(y: up ? 0 : 12)
            }
            .offset(y: -40)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.45)) { up = true }
            try? await Task.sleep(for: .milliseconds(900))
            done()
        }
    }
}

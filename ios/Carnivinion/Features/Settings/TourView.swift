import SwiftUI

/// The short tour on the first start, and again from Optionen › App (web `openTour`, `renderTour`): swipe or tap through, skip any time.
struct TourView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var sizeClass
    @State private var page = 0
    /// The page's string id and its picture.
    private let pages = [("welcome", "brand"), ("wheel", "tab-kingdom"), ("table", "lock"), ("podium", "badge-first")]

    var body: some View {
        let last = page == pages.count - 1
        VStack(spacing: 16) {
            HStack {
                Spacer()
                Button(t("tutSkip")) { dismiss() }
                    .buttonStyle(StallButtonStyle())
                    .accessibilityIdentifier("tourSkip")
            }
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    VStack(spacing: 16) {
                        Image(pages[index].1)
                            .resizable()
                            .scaledToFit()
                            .frame(width: sizeClass == .compact ? 64 : 120, height: sizeClass == .compact ? 64 : 120)   // sideways (#22)
                            .accessibilityHidden(true)
                        Text(t("tour.\(pages[index].0).t")).font(.fair(30))
                        Text(t("tour.\(pages[index].0).d")).font(.text(17)).foregroundStyle(Theme.muted)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Theme.Space.xl)
                    .padding(.bottom, 40)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            HStack {
                if page > 0 {
                    Button(t("tutBack")) { withAnimation { page -= 1 } }.buttonStyle(StallButtonStyle())
                }
                Spacer()
                Button(last ? t("tutGo") : t("tutNext")) {
                    if last {
                        FairAudio.shared.fanfare()
                        dismiss()
                    } else {
                        withAnimation { page += 1 }
                    }
                }
                .buttonStyle(StallButtonStyle(current: true))
                .accessibilityIdentifier("tourNext")
            }
        }
        .padding(Theme.Space.l)
        .foregroundStyle(Theme.text)
        .background(Theme.surface.ignoresSafeArea())
    }
}

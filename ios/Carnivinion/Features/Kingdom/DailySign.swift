import SwiftUI

/// The kingdom of the day on a small wooden sign, left of the game mode sign (#88): a tap shows it with "Play this".
struct DailySign: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var kingdom: RecommendedKingdom?
    @State private var open = false

    var body: some View {
        ZStack {   // not a Group: an empty Group passes its onChange to no view, so nothing was ever picked
            if let kingdom {
                Button { open = true } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(t("dailyT")).font(.text(11, relativeTo: .caption).weight(.bold)).opacity(0.85)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
                        Text(kingdom.n).font(.card(16)).foregroundStyle(.white)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(Theme.paleGold)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(LinearGradient(colors: [Color(hex: 0x8A5E3C), Theme.woodDark],
                                                                                       startPoint: .top, endPoint: .bottom)))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.gold, lineWidth: 2))
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 3)
                    .rotationEffect(.degrees(1))
                }
                .buttonStyle(PressStyle())
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("dailyKingdom")
                .sheet(isPresented: $open) { OfficialSheet(daily: kingdom).environment(model).environment(assets) }
            }
        }
        // a new day while the app stayed open picks the next one
        .onChange(of: phase, initial: true) { if phase == .active { kingdom = model.dailyKingdom() } }
        .onChange(of: model.settings.owned) { kingdom = model.dailyKingdom() }
    }
}

import SwiftUI

/// Podium: what did we play, who won? Laid out like the web's history page: a wooden switch between
/// history and favourites, the podium sign, and one cream card per game with stall buttons.
/// Results, the podium itself and achievements follow (milestone 4).
struct PodiumView: View {
    @Environment(AppModel.self) private var model
    @State private var page = Page.history
    /// The delete button tapped once: it reads "Sicher?" and disarms after three seconds (web `clearhist`).
    @State private var armed: Sweep?

    enum Page: Hashable { case history, favorites, podium }
    enum Sweep { case noResult, all }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                WoodSegment(selection: $page, options: [(.history, t("history")), (.favorites, t("favorites"))])
                    .padding(.top, SettingsView.garland)
                if page != .favorites {
                    Button { page = page == .podium ? .history : .podium } label: {
                        Label { Text(t("podium")).font(.card(18)) } icon: { Image(systemName: "crown.fill").accessibilityHidden(true) }
                            .foregroundStyle(Theme.paleGold)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.red))
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.gold, lineWidth: 2))
                            .shadow(color: .black.opacity(0.3), radius: 3, y: 3)
                            .rotationEffect(.degrees(-1.5))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityAddTraits(page == .podium ? .isSelected : [])
                }
                switch page {
                case .podium: empty(t("podiumEmpty") + "\n" + t("comingSoon"))
                case .history: list(model.history, empty: t("noHistory"))
                case .favorites: list(model.history.filter(\.favorite), empty: t("noFav"))
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 24)
            .contentShape(Rectangle())
            .onTapGesture { armed = nil }
        }
        .onChange(of: page) { armed = nil }
        .onDisappear { armed = nil }
        .task(id: armed) {
            guard armed != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { armed = nil }
        }
    }

    private func empty(_ text: String) -> some View {
        Text(text)
            .font(.text(16).weight(.semibold))
            .foregroundStyle(Theme.muted)
            .multilineTextAlignment(.center)
            .halo()
            .padding(.vertical, 26)
            .padding(.horizontal, 8)
    }

    @ViewBuilder
    private func list(_ games: [Game], empty text: String) -> some View {
        if games.isEmpty {
            empty(text)
        } else {
            let open = model.gamesWithoutResult.count
            if page == .history, open > 0 {
                sweepButton(.noResult, "\(t("delNoRes")) (\(open))").frame(maxWidth: .infinity)
            }
            ForEach(games) { gameCard($0) }
            if page == .history {
                sweepButton(.all, t("clearAll"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            }
        }
    }

    /// First tap arms, second tap within three seconds deletes.
    private func sweepButton(_ sweep: Sweep, _ title: String) -> some View {
        Button(armed == sweep ? t("sure") : title) {
            guard armed == sweep else { armed = sweep; return }
            armed = nil
            model.deleteGamesWithoutResult()
        }
        .buttonStyle(StallButtonStyle(danger: true))
    }

    /// One played game (web `.saveditem`): emblems, date, the cards, and what you can do with it.
    private func gameCard(_ game: Game) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                ForEach(game.kingdom.boxes, id: \.self) { Emblem(box: $0, size: 30) }
            }
            Text(game.date.formatted(date: .abbreviated, time: .shortened))
                .font(.text(14).weight(.semibold))
                .foregroundStyle(Theme.muted)
            Text(summary(game.kingdom))
                .font(.text(15.5))
                .foregroundStyle(Theme.text)
            HStack(spacing: 8) {
                Button(t("open")) { model.open(game) }
                if page == .history {
                    Button("\(game.favorite ? "★" : "☆") \(t("favorite"))") { toggleFavorite(game) }
                        .accessibilityAddTraits(game.favorite ? .isSelected : [])
                }
                Button(t("del")) { delete(game) }.buttonStyle(StallButtonStyle(danger: true))
            }
            .buttonStyle(StallButtonStyle())
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface))
        .shadow(color: .black.opacity(0.18), radius: 8, y: 6)
    }

    /// The kingdom cards, then the landscapes after a bar (web `kingdomSummary`).
    private func summary(_ kingdom: Kingdom) -> String {
        let cards = kingdom.supply.map(model.cardName).joined(separator: ", ")
        return kingdom.landscapes.isEmpty ? cards : cards + " | " + kingdom.landscapes.map(model.cardName).joined(separator: ", ")
    }

    private func toggleFavorite(_ game: Game) {
        guard let i = model.history.firstIndex(where: { $0.id == game.id }) else { return }
        model.history[i].favorite.toggle()
    }

    /// In the history a game goes away; in the favourites it is only no longer kept.
    private func delete(_ game: Game) {
        if page == .favorites { toggleFavorite(game) } else { model.history.removeAll { $0.id == game.id } }
    }
}

import SwiftUI

/// Podium: what did we play, who won? Rough version: history and favourites.
/// Results, podium and achievements follow (milestone 4).
struct PodiumView: View {
    @Environment(AppModel.self) private var model
    @State private var view = Page.history

    enum Page: Hashable { case history, favorites, podium }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker(t("podium"), selection: $view) {
                    Text(t("history")).tag(Page.history)
                    Text(t("favorites")).tag(Page.favorites)
                    Text(t("podium")).tag(Page.podium)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)

                switch view {
                case .history:
                    gameList(model.history, empty: t("historyEmpty"))
                case .favorites:
                    gameList(model.history.filter(\.favorite), empty: t("favoritesEmpty"))
                case .podium:
                    EmptyState(icon: "trophy", text: t("podiumEmpty") + "\n" + t("comingSoon"))
                }
            }
            .navigationTitle(t("podium"))
        }
    }

    @ViewBuilder
    private func gameList(_ games: [Game], empty: String) -> some View {
        if games.isEmpty {
            EmptyState(icon: "clock.arrow.circlepath", text: empty)
        } else {
            List {
                ForEach(games) { game in row(game) }
                    .onDelete { offsets in
                        let ids = offsets.map { games[$0].id }
                        model.history.removeAll { ids.contains($0.id) }
                    }
            }
        }
    }

    private func row(_ game: Game) -> some View {
        HStack(spacing: 12) {
            Button { model.open(game) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.date.formatted(date: .abbreviated, time: .shortened))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.text)
                    Text(game.kingdom.supply.map(model.cardName).joined(separator: ", "))
                        .font(.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            Button { toggleFavorite(game) } label: {
                Image(systemName: game.favorite ? "star.fill" : "star")
                    .accessibilityHidden(true)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(t("favorites"))
        }
    }

    private func toggleFavorite(_ game: Game) {
        guard let i = model.history.firstIndex(where: { $0.id == game.id }) else { return }
        model.history[i].favorite.toggle()
    }
}

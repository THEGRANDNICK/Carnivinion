import SwiftUI

/// Podium: what did we play, who won? Laid out like the web's history page: a wooden switch between
/// history and favourites, the podium sign, and one cream card per game with stall buttons.
/// A game's result, the podium itself, players and their titles open as sheets.
struct PodiumView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page = Page.history
    /// The delete button tapped once: it reads "Sicher?" and disarms after three seconds (web `clearhist`).
    @State private var armed: Sweep?
    @State private var sheet: PodiumSheet?
    @State private var fame = false
    @Environment(FriendsSync.self) private var friends

    enum Page: Hashable { case history, favorites, podium }
    enum Sweep: Hashable { case noResult, all, game(UUID) }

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
                case .podium:
                    PodiumStandings { sheet = $0 }
                        .task { await friends.sync(model) }   // the friends' newest results first, like the web
                case .history: list(model.history, empty: EmptyState(icon: "clock.arrow.circlepath", text: t("noHistory")))
                case .favorites: list(model.history.filter(\.favorite), empty: EmptyState(icon: "star", text: t("noFav")))
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 24)
            .contentShape(Rectangle())
            .onTapGesture { armed = nil }
            .accessibilityAddTraits(.isButton)
        }
        .fairParallax()
        .sensoryFeedback(.warning, trigger: armed) { _, new in new != nil }
        .onChange(of: model.hasFameNews, initial: true) { if model.hasFameNews, sheet == nil { fame = true } }
        .sheet(item: $sheet, onDismiss: { if model.fameNews != nil { fame = true } }, content: { sheet in
            Group {
                switch sheet {
                case .result(let id): ResultSheet(gameID: id)
                case .player(let name): PlayerSheet(name: name) { self.sheet = $0 }
                case .title(let id, let player): TitleSheet(id: id, player: player) { self.sheet = $0 }
                case .allTitles: AllTitlesSheet { self.sheet = $0 }
                }
            }
            .environment(model)
            .overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
        })
        .sheet(isPresented: $fame, onDismiss: { model.fameNews = nil }, content: {
            if let news = model.fameNews {
                FameSheet(leader: news.leader, gained: news.gained) { page = .podium }
            }
        })
        .onChange(of: page) { armed = nil }
        .onDisappear { armed = nil }
        .task(id: armed) {
            guard armed != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { armed = nil }
        }
    }

    @ViewBuilder
    private func list(_ games: [Game], empty: EmptyState) -> some View {
        if games.isEmpty {
            empty
        } else {
            let open = model.gamesWithoutResult.count
            if page == .history, open > 0 {
                sweepButton(.noResult, "\(t("delNoRes")) (\(open))").frame(maxWidth: .infinity)
            }
            ForEach(games) { gameCard($0) }
            if page == .history, model.history.contains(where: { !$0.favorite && $0.id != model.currentGameID }) {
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
            switch sweep {
            case .game(let id): model.deleteGame(id)
            case .noResult: model.deleteGamesWithoutResult()
            case .all: model.clearHistory()
            }
        }
        .buttonStyle(StallButtonStyle(danger: true))
    }

    /// One played game (web `.saveditem`): emblems, date, the cards, and what you can do with it.
    private func gameCard(_ game: Game) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            // a game from the website may name many boxes: the emblems wrap instead of widening the card
            WrapLayout(spacing: 6, leading: true) {
                ForEach(game.kingdom.boxes, id: \.self) { Emblem(box: $0, size: 30) }
            }
            Text(game.date, format: Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: Lang.code)))
                .font(.text(14).weight(.semibold))
                .foregroundStyle(Theme.muted)
            Text(summary(game.kingdom))
                .font(.text(15.5))
                .foregroundStyle(Theme.text)
            if let result = game.result { resultLine(result) }
            // side by side, or one under the other at the largest text sizes so nothing is cut
            let buttons = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(WrapLayout(spacing: 8, leading: true))
            buttons {
                Button(t("open")) { model.open(game) }
                if page == .history {
                    Button("👑 \(t("result"))") { sheet = .result(game.id) }
                    Button("\(game.favorite ? "★" : "☆") \(t("favorite"))") { toggleFavorite(game) }
                        .accessibilityLabel(t("favorite"))
                        .accessibilityAddTraits(game.favorite ? .isSelected : [])
                    sweepButton(.game(game.id), t("del"))
                } else {
                    Button(t("del")) { toggleFavorite(game) }.buttonStyle(StallButtonStyle(danger: true))
                }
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

    /// "👑 Ann with Ben (31), Cid (20)" (web `.resline`).
    private func resultLine(_ result: GameResult) -> some View {
        let others = result.p.filter { !result.w.contains($0) }
            .map { n in result.pts[n].map { "\(n) (\($0.formatted(.number.grouping(.never))))" } ?? n }
        let rest = others.isEmpty ? "" : " \(t("with")) " + others.joined(separator: ", ")
        return (Text("👑 ") + Text(result.w.joined(separator: " & ")).bold() + Text(rest))
            .font(.text(15))
            .foregroundStyle(Theme.text)
            .padding(.top, 2)
    }

    /// The kingdom cards, then the landscapes after a bar (web `kingdomSummary`).
    private func summary(_ kingdom: Kingdom) -> String {
        let cards = kingdom.supply.map(model.cardName).joined(separator: ", ")
        return kingdom.landscapes.isEmpty ? cards : cards + " | " + kingdom.landscapes.map(model.cardName).joined(separator: ", ")
    }

    /// In the favourites "Löschen" only takes the star away; in the history the game goes (armed first).
    private func toggleFavorite(_ game: Game) {
        guard let i = model.history.firstIndex(where: { $0.id == game.id }) else { return }
        model.history[i].favorite.toggle()
    }
}

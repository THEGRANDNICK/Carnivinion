import SwiftUI

/// Podium: what did we play, who won? Laid out like the web's history page: a wooden switch between the podium and
/// the history (a star shows only the favourites), and one cream card per game with stall buttons.
/// A game's result, the podium itself, players and their titles open as sheets.
struct PodiumView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page = Page.podium
    /// The history shows only the favourites: the kingdoms kept by name and the starred games.
    @State private var favOnly = false
    /// The delete button tapped once: it reads "Sicher?" and disarms after three seconds (web `clearhist`).
    @State private var armed: Sweep?
    @State private var sheet: PodiumSheet?
    @State private var fame = false
    @State private var sharing = false
    /// The favourite being renamed, and the name typed for it.
    @State private var renaming: Favorite?
    @State private var newName = ""
    @Environment(FriendsSync.self) private var friends

    enum Page: Hashable { case history, podium }
    enum Sweep: Hashable { case noResult, all, game(UUID), favorite(UUID) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                // the podium first: it is what the tab is named after
                WoodSegment(selection: $page, options: [(.podium, t("podium")), (.history, t("history"))])
                    .padding(.top, SettingsView.garland)
                switch page {
                case .podium:
                    PodiumStandings { sheet = $0 }
                        .task { await friends.sync(model) }   // the friends' newest results first, like the web
                    if model.history.contains(where: { $0.result != nil }) {
                        Button { sharing = true } label: { Label(t("shareScores"), systemImage: "square.and.arrow.up") }
                            .buttonStyle(StallButtonStyle())
                    }
                case .history: history
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 24)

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
        .sheet(isPresented: $sharing) { ScoreShareSheet().environment(model) }
        .alert(t("favName"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
               presenting: renaming) { favorite in
            TextField(t("favName"), text: $newName)
            Button(t("cancel"), role: .cancel) {}
            Button(t("renameDo")) { rename(favorite.id) }
        }
        .sheet(isPresented: $fame, onDismiss: { model.fameNews = nil }, content: {
            if let news = model.fameNews {
                FameSheet(leader: news.leader, gained: news.gained) { page = .podium }
            }
        })
        .onChange(of: page) { armed = nil }
        .onChange(of: favOnly) { armed = nil }
        .onDisappear { armed = nil }
        .task(id: armed) {
            guard armed != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { armed = nil }
        }
    }

    /// The games, or with the star only the favourites.
    @ViewBuilder private var history: some View {
        Button { favOnly.toggle() } label: { Label(t("favorites"), systemImage: favOnly ? "star.fill" : "star") }
            .buttonStyle(StallButtonStyle(current: favOnly))
            .accessibilityAddTraits(favOnly ? .isSelected : [])
            .accessibilityIdentifier("favFilter")
            .frame(maxWidth: .infinity, alignment: .leading)
        if favOnly {
            ForEach(model.settings.favorites) { favoriteCard($0) }
            let none = model.settings.favorites.isEmpty
            list(model.history.filter(\.favorite), empty: none ? EmptyState(icon: "star", text: t("noFav")) : nil)
        } else {
            list(model.history, empty: EmptyState(icon: "clock.arrow.circlepath", text: t("noHistory")))
        }
    }

    @ViewBuilder
    private func list(_ games: [Game], empty: EmptyState?) -> some View {
        if games.isEmpty {
            empty
        } else {
            let open = model.gamesWithoutResult.count
            if !favOnly, open > 0 {
                sweepButton(.noResult, "\(t("delNoRes")) (\(open))").frame(maxWidth: .infinity)
            }
            ForEach(games) { gameCard($0) }
            if !favOnly, model.history.contains(where: { !$0.favorite && $0.id != model.currentGameID }) {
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
            case .favorite(let id): model.settings.favorites.removeAll { $0.id == id }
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
            // a friend's result without its kingdom has nothing to open (web `noKingdomShared`)
            if game.kingdom.supply.isEmpty { Text(t("noKingdomShared")).font(.text(14)).foregroundStyle(Theme.muted) }
            // side by side, or one under the other at the largest text sizes so nothing is cut
            let buttons = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(WrapLayout(spacing: 8, leading: true))
            // the card itself opens the game; the row keeps only what is done to it
            buttons {
                if !favOnly {
                    Button { sheet = .result(game.id) } label: {
                        Label(t("result"), systemImage: "crown.fill")
                    }
                }
                if !game.kingdom.supply.isEmpty {
                    Button { toggleFavorite(game) } label: {
                        Label(t("favorite"), systemImage: game.favorite ? "star.fill" : "star")
                    }
                    .accessibilityAddTraits(game.favorite ? .isSelected : [])
                }
                if !favOnly { sweepButton(.game(game.id), t("del")) }
            }
            .buttonStyle(StallButtonStyle())
            .padding(.top, 6)
        }
        .modifier(GameCard(open: game.kingdom.supply.isEmpty ? nil : { model.open(game) }))
    }

    /// A kingdom kept by name (web `ST.favorites`): it opens on the table; "Löschen" takes it away.
    private func favoriteCard(_ favorite: Favorite) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            WrapLayout(spacing: 6, leading: true) {
                ForEach(favorite.kingdom.boxes, id: \.self) { Emblem(box: $0, size: 30) }
            }
            if !favorite.name.isEmpty { Text(favorite.name).font(.fair(19)).foregroundStyle(Theme.text) }
            Text(summary(favorite.kingdom))
                .font(.text(15.5))
                .foregroundStyle(Theme.text)
            WrapLayout(spacing: 8, leading: true) {
                Button(t("renameDo")) { newName = favorite.name; renaming = favorite }.buttonStyle(StallButtonStyle())
                sweepButton(.favorite(favorite.id), t("del"))
            }
            .padding(.top, 6)
        }
        .modifier(GameCard { model.open(favorite) })
    }

    /// The cream card of a game or favourite; tapping it opens the kingdom, if there is one.
    private struct GameCard: ViewModifier {
        let open: (() -> Void)?

        func body(content: Content) -> some View {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { open?() }
                .accessibilityAddTraits(open == nil ? [] : .isButton)
                .accessibilityAction(named: t("open")) { open?() }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface))
                .shadow(color: .black.opacity(0.18), radius: 8, y: 6)
        }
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

    private func rename(_ id: UUID) {
        guard let i = model.settings.favorites.firstIndex(where: { $0.id == id }) else { return }
        model.settings.favorites[i].name = newName.trimmingCharacters(in: .whitespaces)
    }

    /// In the favourites "Löschen" only takes the star away; in the history the game goes (armed first).
    private func toggleFavorite(_ game: Game) {
        guard let i = model.history.firstIndex(where: { $0.id == game.id }) else { return }
        model.history[i].favorite.toggle()
    }
}

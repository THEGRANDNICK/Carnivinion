import SwiftUI

/// Verlauf: the games played, newest first, like the web's history page, opened from the Podium or "More"; a star shows only the favourites,
/// the kingdoms kept by name. One cream card per game with stall buttons; tapping a card opens its kingdom.
struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    /// With VoiceOver an armed delete waits until it is tapped again: reading the card takes longer than four seconds.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// The history shows only the favourites: the kingdoms kept by name and the starred games.
    @State private var favOnly = false
    /// The delete button tapped once: it reads "Wirklich löschen?" and disarms after four seconds (DESIGN §11).
    @State private var armed: Sweep?
    @State private var sheet: PodiumSheet?
    @State private var fame = false
    /// The favourite being renamed, and the name typed for it.
    @State private var renaming: Favorite?
    @State private var newName = ""
    /// The bin at the top was tapped: the sheet asks which games go.
    @State private var sweeping = false

    enum Sweep: Hashable { case noResult, all, game(UUID), favorite(UUID) }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Theme.Space.m) {   // hundreds of games: only the cards on screen are built (#79)
                // a page of its own, not a tab: its title and the ✕ of every sheet, back to the Podium or the Kingdom
                HStack(spacing: Theme.Space.m) {
                    SheetTitle(title: t("history")).frame(maxWidth: .infinity, alignment: .leading)
                    CloseButton(id: "closeHistory") { model.closeHistory() }
                }
                history
            }
                .padding(.top, Theme.Space.garland)
                .padding(.horizontal, Theme.Space.l)
                .padding(.bottom, Theme.Space.xxl)
        }
        .fairParallax()
        .sensoryFeedback(.warning, trigger: armed) { _, new in new != nil }
        .sheet(item: $sheet, onDismiss: { if model.fameNews != nil { fame = true } }, content: { sheet in
            if case .result(let id) = sheet {
                ResultSheet(gameID: id).environment(model).overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
            }
        })
        .sheet(isPresented: $fame, onDismiss: { model.fameNews = nil }, content: {
            if let news = model.fameNews {
                FameSheet(leader: news.leader, gained: news.gained) {
                    model.fameNews = nil   // read here: the Podium tab would show the news a second time
                    model.tab = .podium
                }
            }
        })
        // a small parchment sheet with the name, not a system alert
        .sheet(item: $renaming) { favorite in
            FairSmallSheet(title: t("favName")) {
                TextField(t("favName"), text: $newName).fairField().submitLabel(.done).onSubmit { rename(favorite.id) }
                Button(t("renameDo")) { rename(favorite.id) }.buttonStyle(StallButtonStyle(current: true))
            }
        }
        // which games go: this sheet is the question, so each choice deletes at once (favourites and the game on the table stay)
        .sheet(isPresented: $sweeping) {
            FairSmallSheet(title: t("del")) {
                let open = model.gamesWithoutResult.count
                if open > 0 {
                    Button("\(t("delNoRes")) (\(open))") { model.deleteGamesWithoutResult(); sweeping = false }
                        .buttonStyle(StallButtonStyle(danger: true))
                        .accessibilityIdentifier("sweepNoResult")
                }
                Button(t("clearAll")) { model.clearHistory(); sweeping = false }
                    .buttonStyle(StallButtonStyle(danger: true))
                    .accessibilityIdentifier("sweepAll")
            }
        }
        .onChange(of: favOnly) { armed = nil }
        .onDisappear { armed = nil }
        .task(id: armed) {
            guard armed != nil, !voiceOver else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { armed = nil }
        }
    }

    /// The games, or with the star only the favourites; the filter on top, the sweeps at the end.
    @ViewBuilder private var history: some View {
        HStack {
            Button { favOnly.toggle() } label: { Label(t("favorites"), systemImage: favOnly ? "star.fill" : "star") }
                .buttonStyle(StallButtonStyle(current: favOnly))
                .accessibilityAddTraits(favOnly ? .isSelected : [])
                .accessibilityIdentifier("favFilter")
            Spacer()
            // the sweeps at the top, behind one bin, instead of at the end of a long list (owner 2026-12-19)
            if !favOnly, model.history.contains(where: { !$0.favorite && $0.id != model.currentGameID }) {
                Button { sweeping = true } label: {
                    Image(systemName: "trash").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.redText)
                }
                .buttonStyle(StallButtonStyle())
                .accessibilityLabel(t("clearAll"))
                .accessibilityIdentifier("historyBin")
            }
        }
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
            ForEach(games) { gameCard($0) }
        }
    }

    /// First tap arms, second tap within four seconds deletes.
    private func sweepButton(_ sweep: Sweep, _ title: String) -> some View {
        Button(armed == sweep ? t("reallyDelete") : title) {
            guard armed == sweep else {
                armed = sweep
                AccessibilityNotification.Announcement(t("reallyDelete")).post()
                return
            }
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
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            // a game from the website may name many boxes: the emblems wrap instead of widening the card
            WrapLayout(spacing: Theme.Space.xs, leading: true) {
                ForEach(game.kingdom.boxes, id: \.self) { Emblem(box: $0, size: 30) }
            }
            Text(GameDate.text(game.date, today: t("today"), language: Lang.code))
                .font(.text(14).weight(.semibold))
                .foregroundStyle(Theme.muted)
            Text(summary(game.kingdom))
                .font(.text(15.5))
                .foregroundStyle(Theme.text)
            if let result = game.result { resultLine(result) }
            // a friend's result without its kingdom has nothing to open (web `noKingdomShared`)
            if game.kingdom.supply.isEmpty { Text(t("noKingdomShared")).font(.text(14)).foregroundStyle(Theme.muted) }
            // side by side, or one under the other at the largest text sizes so nothing is cut
            let buttons = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.s))
                : AnyLayout(WrapLayout(spacing: Theme.Space.s, leading: true))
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
            .padding(.top, Theme.Space.s)
        }
        .modifier(GameCard(open: game.kingdom.supply.isEmpty ? nil : { model.open(game) }))
    }

    /// A kingdom kept by name (web `ST.favorites`): it opens on the table; "Löschen" takes it away.
    private func favoriteCard(_ favorite: Favorite) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            WrapLayout(spacing: Theme.Space.xs, leading: true) {
                ForEach(favorite.kingdom.boxes, id: \.self) { Emblem(box: $0, size: 30) }
            }
            if !favorite.name.isEmpty { Text(favorite.name).font(.fair(19)).foregroundStyle(Theme.text) }
            Text(summary(favorite.kingdom))
                .font(.text(15.5))
                .foregroundStyle(Theme.text)
            WrapLayout(spacing: Theme.Space.s, leading: true) {
                Button(t("renameDo")) { newName = favorite.name; renaming = favorite }.buttonStyle(StallButtonStyle())
                sweepButton(.favorite(favorite.id), t("del"))
            }
            .padding(.top, Theme.Space.s)
        }
        .modifier(GameCard { model.open(favorite) })
    }

    /// The panel of a game or favourite, like every card in the app; tapping it opens the kingdom, if there is one.
    private struct GameCard: ViewModifier {
        let open: (() -> Void)?

        func body(content: Content) -> some View {
            Panel {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Theme.Space.m)
                    .contentShape(Rectangle())
                    .onTapGesture { open?() }
                    // one VoiceOver element per card; its buttons become the card's actions
                    .accessibilityElement(children: .combine)
                    .accessibilityAction { open?() }
                    .accessibilityAddTraits(open == nil ? [] : .isButton)
                    .accessibilityAction(named: t("open")) { open?() }
            }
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
    }

    /// The kingdom cards, then the landscapes after a bar (web `kingdomSummary`).
    private func summary(_ kingdom: Kingdom) -> String {
        let cards = kingdom.supply.map(model.cardName).joined(separator: ", ")
        return kingdom.landscapes.isEmpty ? cards : cards + " | " + kingdom.landscapes.map(model.cardName).joined(separator: ", ")
    }

    private func rename(_ id: UUID) {
        guard let i = model.settings.favorites.firstIndex(where: { $0.id == id }) else { return }
        model.settings.favorites[i].name = newName.trimmingCharacters(in: .whitespaces)
        renaming = nil
    }

    /// In the favourites "Löschen" only takes the star away; in the history the game goes (armed first).
    private func toggleFavorite(_ game: Game) {
        guard let i = model.history.firstIndex(where: { $0.id == game.id }) else { return }
        model.history[i].favorite.toggle()
    }
}

import SwiftUI

/// Podium: who won? The standings of the players; the games played open in Verlauf below them.
/// A game's result, the podium itself, players and their titles open as sheets.
struct PodiumView: View {
    @Environment(AppModel.self) private var model
    @State private var sheet: PodiumSheet?
    @State private var fame = false
    @State private var sharing = false
    @Environment(FriendsSync.self) private var friends

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.m) {
                PodiumStandings { sheet = $0 }
                    .task { await friends.sync(model) }   // the friends' newest results first, like the web
                if model.history.contains(where: { $0.result != nil }) {
                    Button { sharing = true } label: { Label(t("shareScores"), systemImage: "square.and.arrow.up") }
                        .buttonStyle(StallButtonStyle())
                }
                // the games played, also before the first result: History left the tab bar for here and "More"
                Button(t("history") + " ▸") { model.showHistory() }
                    .buttonStyle(StallButtonStyle())
                    .accessibilityIdentifier("toHistory")
            }
            .padding(.top, Theme.Space.garland)
            .padding(.horizontal, Theme.Space.l)
            .padding(.bottom, Theme.Space.xxl)
        }
        .fairParallax()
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
        .sheet(isPresented: $fame, onDismiss: { model.fameNews = nil }, content: {
            if let news = model.fameNews { FameSheet(leader: news.leader, gained: news.gained) {} }
        })
    }
}

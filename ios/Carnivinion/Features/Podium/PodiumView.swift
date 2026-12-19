import SwiftUI

/// Podium: who won? The standings of the players; the games played open in Verlauf below them.
/// A game's result, the podium itself, players and their titles open as sheets.
struct PodiumView: View {
    @Environment(AppModel.self) private var model
    @State private var sheet: PodiumSheet?
    @State private var fame = false
    @Environment(FriendsSync.self) private var friends

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.m) {
                StageTitle(title: t("podium"))   // every tab names itself (#35, D9)
                PodiumStandings { sheet = $0 }
                    .task { await friends.sync(model) }   // the friends' newest results first, like the web
                // sharing and the games played sit in the header, beside the language (owner 2026-12-19)
                // no results yet: no row of buttons under the standings, so scanning a friend's results stands here
                if !model.history.contains(where: { $0.result != nil }) {
                    Button { model.scanning = true } label: { Label(t("scan"), systemImage: "qrcode.viewfinder") }
                        .buttonStyle(StallButtonStyle())
                        .accessibilityIdentifier("podiumScan")
                }
            }
            .padding(.top, Theme.Space.garland)
            .padding(.horizontal, Theme.Space.l)
            .padding(.bottom, Theme.Space.xxl)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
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
        .sheet(isPresented: Bindable(model).sharingScores) { ScoreShareSheet().environment(model) }
        .sheet(isPresented: $fame, onDismiss: { model.fameNews = nil }, content: {
            if let news = model.fameNews { FameSheet(leader: news.leader, gained: news.gained) {} }
        })
    }
}

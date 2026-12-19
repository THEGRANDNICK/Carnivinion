import SwiftUI

/// The Black Market deck: either fifteen unused kingdom cards drawn from the boxes, kept for the kingdom on the table by
/// the draw flow (not stored) and drawn anew only by the button; or, with "deal" off in Optionen, the players' own deck,
/// which they may scan or pick by hand (stored) or simply leave unknown.
struct BlackMarketSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(DrawFlow.self) private var flow
    @Environment(FriendsSync.self) private var friends
    @State private var deck: [String] = []
    @State private var shown: CardKey?
    @State private var picking = false
    @State private var scanning = false

    var body: some View {
        ParchmentSheet(title: t("mat.blackmarket")) {
            if model.settings.bmDraw { drawn } else { own }
        }
        .onAppear { if model.settings.bmDraw { deck = flow.blackMarketDeck() } }
        .sheet(item: $shown) { CardPager(start: $0.id, keys: $0.all).environment(model).environment(assets) }
        .sheet(isPresented: $picking) { BlackMarketPicker().environment(model).environment(assets) }
        .sheet(isPresented: $scanning) {
            ScanView(pick: { model.settings.bmDeck = $0 })
                .background(FairBackground(tilts: false))
                .overlay(alignment: .topTrailing) { CloseButton(id: "closeScan") { scanning = false }.padding(Theme.Space.m) }
                .environment(model).environment(friends).environment(assets)
        }
    }

    @ViewBuilder private var drawn: some View {
        Text(t("note.blackmarket")).font(.text(15)).foregroundStyle(Theme.muted)
        list(deck)
        Button(t("drawAgain")) { draw() }
            .buttonStyle(StallButtonStyle())
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var own: some View {
        let cards = model.settings.bmDeck.sorted { model.cardName($0).localizedCompare(model.cardName($1)) == .orderedAscending }
        Text(t(cards.isEmpty ? "bmOwnUnknown" : "bmOwnCount", ["n": "\(cards.count)"]))
            .font(.text(15)).foregroundStyle(Theme.muted)
        list(cards)
        WrapLayout(spacing: Theme.Space.s) {
            Button { scanning = true } label: { Label(t("bmScan"), systemImage: "camera") }
            Button { picking = true } label: { Label(t("bmPick"), systemImage: "checklist") }
            if !cards.isEmpty { Button(t("bmClear")) { model.settings.bmDeck = [] } }
        }
        .buttonStyle(StallButtonStyle())
        .frame(maxWidth: .infinity)
    }

    private func list(_ cards: [String]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(cards, id: \.self) { card in
                Button { shown = CardKey(id: card, all: cards) } label: { CatalogRow(key: card) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func draw() {
        deck = flow.blackMarketDeck(redraw: true)
        FairAudio.shared.play(.card)
    }
}

/// The own Black Market deck by hand: every owned kingdom card, tap to put it in or take it out.
struct BlackMarketPicker: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""

    var body: some View {
        let all = model.engine().ownedPool().kingdom
            .filter { query.isEmpty || model.cardName($0).localizedStandardContains(query) }
            .sorted { model.cardName($0).localizedCompare(model.cardName($1)) == .orderedAscending }
        ParchmentSheet(title: "\(t("mat.blackmarket")) · \(model.settings.bmDeck.count)") {
            TextField(t("searchCards"), text: $query)
                .fairField()
                .autocorrectionDisabled()
                .accessibilityIdentifier("bmSearch")
            LazyVStack(spacing: 0) {
                ForEach(all, id: \.self) { key in
                    let inDeck = model.settings.bmDeck.contains(key)
                    Button { toggle(key) } label: {
                        HStack(spacing: Theme.Space.s) {
                            Image(systemName: inDeck ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 22)).foregroundStyle(inDeck ? Theme.redText : Theme.muted)
                            CatalogRow(key: key)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(inDeck ? .isSelected : [])
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.settings.bmDeck.count)
    }

    private func toggle(_ key: String) {
        if let index = model.settings.bmDeck.firstIndex(of: key) {
            model.settings.bmDeck.remove(at: index)
        } else {
            model.settings.bmDeck.append(key)
        }
    }
}

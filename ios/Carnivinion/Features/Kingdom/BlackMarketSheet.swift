import SwiftUI

/// The Black Market deck to build from the boxes: fifteen unused kingdom cards, drawn anew on each open (not stored).
struct BlackMarketSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    let kingdom: Kingdom
    @State private var deck: [String] = []
    @State private var shown: CardKey?

    var body: some View {
        ParchmentSheet(title: t("mat.blackmarket")) {
            Text(t("note.blackmarket")).font(.text(15)).foregroundStyle(Theme.muted)
            LazyVStack(spacing: 0) {
                ForEach(deck, id: \.self) { card in
                    Button { shown = CardKey(id: card, all: deck) } label: { CatalogRow(key: card) }
                        .buttonStyle(.plain)
                }
            }
            Button(t("drawAgain")) { draw() }
                .buttonStyle(StallButtonStyle())
                .frame(maxWidth: .infinity)
        }
        .onAppear { if deck.isEmpty { draw() } }
        .sheet(item: $shown) { CardPager(start: $0.id, keys: $0.all).environment(model).environment(assets) }
    }

    private func draw() {
        var engine = model.engine()
        deck = engine.byCost(engine.blackMarketDeck(for: kingdom), name: model.cardName)
        FairAudio.shared.play(.card)
    }
}

import SwiftUI

/// The list view as a compact playset: the landscapes as banners, the kingdom as small tiles (title strip and art),
/// five a row so the whole kingdom fits one phone screen; what goes aside and the setup below.
struct Playset: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    let kingdom: Kingdom
    let order: ([String]) -> [String]
    let open: (String) -> Void
    @State private var blackMarket = false
    /// The Black Market deck of this kingdom, kept while the kingdom stays on the table.
    @State private var blackMarketDeck: [String] = []

    var body: some View {
        let table = TableSetup(data: model.data, kingdom: kingdom, players: model.settings.players)
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            ForEach(order(kingdom.landscapes) + [kingdom.ally, kingdom.prophecy].compactMap { $0 }, id: \.self) { banner($0) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
                ForEach(order(kingdom.piles), id: \.self) { tile($0) }
            }
            Panel {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    let aside = [(kingdom.ferry, "ferry"), (kingdom.mouse, "mouse"), (kingdom.river, "river")]
                        .compactMap { card, label in card.map { ($0, t(label) + ": " + model.cardName($0)) } }
                        + kingdom.boons.map { ($0, t("boonsDeck") + ": " + model.cardName($0)) }
                    if !aside.isEmpty || table.setupFlags.contains("blackmarket") {
                        WrapLayout(spacing: Theme.Space.s, leading: true) {
                            ForEach(aside, id: \.0) { card, text in Button(text) { open(card) }.woodChip() }
                            if table.setupFlags.contains("blackmarket") { Button(t("mat.blackmarket")) { blackMarket = true }.woodChip() }
                        }
                    }
                    Text(t("setup")).font(.fair(20)).padding(.top, Theme.Space.s)
                    ForEach(table.notes.map { setupText($0) }, id: \.self) { Text($0).font(.text(15)) }
                    PlayerStepper(onWood: false)
                }
                .foregroundStyle(Theme.text)
                .padding(Theme.Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .sheet(isPresented: $blackMarket) {
            BlackMarketSheet(kingdom: kingdom, deck: $blackMarketDeck).environment(model).environment(assets)
        }
        .onChange(of: kingdom.inGame) { blackMarketDeck = [] }   // a new kingdom, a new deck
    }

    /// A kingdom card cut to its title strip and art; its name on the type colours while it has no picture.
    private func tile(_ key: String) -> some View {
        let card = model.data.cards[key]
        let marks = pileMarks(key, in: kingdom, name: model.cardName)
        return Button { open(key) } label: {
            Color.clear
                .aspectRatio(1.2, contentMode: .fit)
                .overlay(alignment: .top) {
                    if let photo = picture(key, card) {
                        Image(uiImage: photo).resizable().scaledToFill().accessibilityHidden(true)   // the button says the name
                    } else {
                        VStack(spacing: 0) {
                            Text(model.cardName(key))
                                .font(.card(11, relativeTo: .caption))
                                .lineLimit(2)
                                .minimumScaleFactor(0.6)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(Theme.ink)
                                .padding(2)
                                .frame(maxWidth: .infinity, minHeight: 26)
                                .background(bands(card))
                            if let box = model.data.boxID(of: key) { Emblem(box: box, size: 24).frame(maxHeight: .infinity) }
                        }
                    }
                }
                .background(Theme.paper)
                .overlay(alignment: .bottomLeading) { if let card { CostCoin(card: card, size: 18).padding(2) } }
                .overlay(alignment: .bottomTrailing) { if let mark = marks.first { tag(mark) } }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(locked(key) ? Theme.red : Theme.ink,
                                                                       lineWidth: locked(key) ? 2.5 : 1))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(([model.cardName(key)] + marks).joined(separator: ", "))
        .accessibilityIdentifier(kingdom.supply.contains(key) ? "tablePile" : "")
        .modifier(PileMenu(card: key, on: kingdom.supply.contains(key)))
    }

    /// A landscape as a wide strip: its picture's title and art, or its name on the type colours.
    private func banner(_ key: String) -> some View {
        let card = model.data.cards[key]
        let target = kingdom.traits[key] ?? (key == "Obelisk" ? kingdom.obelisk : nil)
        return Button { open(key) } label: {
            Color.clear
                .frame(height: 52)
                .overlay(alignment: .top) {
                    if let photo = picture(key, card) {
                        Image(uiImage: photo).resizable().scaledToFill().accessibilityHidden(true)   // the button says the name
                    } else {
                        HStack(spacing: 8) {
                            if let card { CostCoin(card: card, size: 24) }
                            Text(model.cardName(key)).font(.card(16)).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 4)
                            Text((card?.t ?? []).map(model.typeName).joined(separator: " – ")).font(.text(13).weight(.heavy))
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 8)
                        .frame(maxHeight: .infinity)
                        .background(bands(card))
                    }
                }
                .overlay(alignment: .bottomTrailing) { if let target { tag(model.cardName(target)) } }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(locked(key) ? Theme.red : Theme.ink,
                                                                       lineWidth: locked(key) ? 2.5 : 1))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(([model.cardName(key)] + [target.map(model.cardName)].compactMap { $0 }).joined(separator: ", "))
        .modifier(PileMenu(card: key, on: kingdom.landscapes.contains(key)))
    }

    private func locked(_ key: String) -> Bool { kingdom.locked.contains(key) }

    /// The card's own picture, else one of its pile's, also a Knight's or Castle's (web `photoFor`).
    private func picture(_ key: String, _ card: Card?) -> UIImage? {
        assets.image(key) ?? card?.g.flatMap { model.data.groups[$0] }?.lazy.compactMap { assets.image($0) }.first
            ?? model.data.pileMembers(key).lazy.compactMap { assets.image($0) }.first
    }

    private func bands(_ card: Card?) -> some View {
        HStack(spacing: 0) { ForEach(Array(Theme.band(card?.t ?? []).enumerated()), id: \.offset) { $0.element } }
    }

    /// Bane, Trait or Obelisk on a tile, red like the table's marks.
    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.text(10, relativeTo: .caption2).weight(.heavy))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: 2).fill(Theme.red))
            .padding(2)
    }
}

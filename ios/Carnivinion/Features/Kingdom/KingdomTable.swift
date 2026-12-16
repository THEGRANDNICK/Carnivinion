import SwiftUI

/// Step 3: the kingdom laid out on a wooden table like the web app – kingdom piles, landscapes, the basic supply,
/// what goes aside and each player's starting deck.
struct KingdomTable: View {
    @Environment(AppModel.self) private var model
    let kingdom: Kingdom
    let order: ([String]) -> [String]
    let open: (String) -> Void
    let reroll: () -> Void

    var body: some View {
        @Bindable var model = model
        let table = TableSetup(data: model.data, kingdom: kingdom, players: model.settings.players)
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Picker(t("sCost"), selection: $model.settings.sort) {
                    Text(t("sCost")).tag(CardSort.cost)
                    Text(t("sName")).tag(CardSort.name)
                    Text(t("sSet")).tag(CardSort.box)
                }
                .pickerStyle(.segmented)
                Button(action: reroll) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.title3.weight(.bold))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.cream))
                        .foregroundStyle(Theme.red)
                        .accessibilityHidden(true)
                }
                .accessibilityLabel(t(kingdom.locked.isEmpty ? "reshuffleCards" : "rerollRest"))
            }
            section(t("kingdomT")) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(table.kingdomPiles(order(kingdom.piles)), id: \.card) { pile in
                        PileTile(pile: pile, note: note(pile.card), lock: lockState(pile.card)) { open(pile.card) }
                    }
                }
            }
            let lands = kingdom.landscapes + [kingdom.ally, kingdom.prophecy].compactMap { $0 }
            if !lands.isEmpty {
                section(t("landscapes")) {
                    VStack(spacing: 10) {
                        ForEach(lands, id: \.self) { key in
                            PileTile(pile: Pile(card: key), note: note(key), lock: lockState(key), wide: true) { open(key) }
                        }
                    }
                }
            }
            section(t("supplyT"), players: true) { row(table.basePiles) }
            if !table.matPiles.isEmpty { section(t("matsT")) { row(table.matPiles) } }
            if !table.aside.isEmpty { section(t("asideT")) { row(table.aside) } }
            section(t("startDeckT")) { row(table.startDeck) }
            section(t("setup")) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(table.notes.map { setupText($0) }, id: \.self) { line in
                        Label(line, systemImage: "circle.fill")
                            .labelStyle(SetupLineStyle())
                    }
                }
                .font(.text(15))
                .foregroundStyle(Theme.cream)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(
            LinearGradient(colors: [Color(hex: 0x6B4630), Color(hex: 0x4E3321)], startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.woodDark, lineWidth: 3))
    }

    private func section<Content: View>(_ title: String, players: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.fair(22, relativeTo: .headline))
                    .foregroundStyle(Theme.cream)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if players { PlayerStepper() }
            }
            content()
        }
    }

    private func row(_ piles: [Pile]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(piles, id: \.self) { pile in
                    SmallPile(pile: pile, name: pile.name.map { t($0) } ?? model.cardName(pile.card),
                              types: model.data.cards[pile.card]?.t ?? [], label: pile.label.map { t($0) }) {
                        if model.data.cards[pile.card] != nil { open(pile.card) }
                    }
                }
            }
        }
    }

    private func lockState(_ key: String) -> PileTile.Lock {
        guard kingdom.supply.contains(key) || kingdom.landscapes.contains(key) else { return .none }
        return kingdom.locked.contains(key) ? .locked : .open
    }

    /// Bane, Approaching Army, Trait or Obelisk mark on a pile.
    private func note(_ key: String) -> String? {
        if key == kingdom.bane { return t("bane") }
        if key == kingdom.army { return t("army") }
        if let target = kingdom.traits[key] ?? (key == "Obelisk" ? kingdom.obelisk : nil) { return model.cardName(target) }
        if let trait = kingdom.traits.first(where: { $0.value == key })?.key { return model.cardName(trait) }
        if key == kingdom.obelisk { return model.cardName("Obelisk") }
        return nil
    }
}

/// One setup note as plain text; "colPart" and "platPart" values are texts of their own.
func setupText(_ note: (key: String, values: [String: String])) -> String {
    let values = note.values.mapValues { $0.hasSuffix("Part") ? t($0, ["v": note.values["v"] ?? ""]) : $0 }
    return Lang.plain(t(note.key, values))
}

/// A small gold dot before each setup line.
struct SetupLineStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.icon.font(.system(size: 6)).foregroundStyle(Theme.gold).accessibilityHidden(true)
            configuration.title
        }
    }
}

/// The − n + Spieler control in the table's supply title.
struct PlayerStepper: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    var onWood = true

    var body: some View {
        @Bindable var model = model
        Stepper(value: $model.settings.players, in: 2...6) {
            Text("\(model.settings.players) " + t("players"))
                .font(.text(15).weight(.semibold))
                .foregroundStyle(onWood ? Theme.cream : Palette.text)
        }
        .fixedSize(horizontal: onWood, vertical: false)
        .environment(\.colorScheme, onWood ? .dark : scheme)
    }
}

/// A kingdom pile as a playing card (web `tileHTML` / `pileHTML`): type band, name, box emblem, types, cost and pile size.
struct PileTile: View {
    enum Lock { case none, open, locked }

    @Environment(AppModel.self) private var model
    let pile: Pile
    var note: String?
    var lock = Lock.none
    var wide = false
    let open: () -> Void

    var body: some View {
        let card = model.data.cards[pile.card]
        ZStack(alignment: .topTrailing) {
            Button(action: open) { face(card, types: card?.t ?? []) }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibility(card))
            if lock != .none {
                Button { model.toggleLock(pile.card) } label: {
                    Image(systemName: lock == .locked ? "lock.fill" : "lock.open")
                        .font(.caption.weight(.bold))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(lock == .locked ? Theme.gold : .white))
                        .foregroundStyle(Theme.ink)
                        .overlay(Circle().strokeBorder(Theme.woodDark.opacity(0.4)))
                        .accessibilityHidden(true)
                }
                .frame(width: 44, height: 44)
                .offset(x: 6, y: -6)
                .accessibilityLabel(t(lock == .locked ? "unkeep" : "keep"))
            }
        }
        .opacity(model.settings.blocked.contains(pile.card) ? 0.5 : 1)
    }

    private func face(_ card: Card?, types: [String]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) { ForEach(Array(Theme.band(types).enumerated()), id: \.offset) { $0.element } }
                .frame(height: wide ? 10 : 34)
                .overlay {
                    if !wide { name.foregroundStyle(Theme.isLight(types) ? Theme.ink : .white).padding(.horizontal, 26) }
                }
            if wide { name.padding(.top, 8).padding(.horizontal, 30) }
            if let note {
                Text(note)
                    .font(.text(12).weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.red))
                    .padding(.top, 6)
            }
            if let box = model.data.boxID(of: pile.card), !wide { Emblem(box: box, size: 54).padding(.vertical, 8) }
            Text(types.map(model.typeName).joined(separator: " – "))
                .font(.text(12).weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(hex: 0x6B5A47))
                .padding(.horizontal, 6)
                .padding(.vertical, wide ? 6 : 0)
            Spacer(minLength: 6)
            HStack {
                if let card { CostCoin(card: card) }
                Spacer()
                if pile.count > 1 { PileCount(count: pile.count) }
            }
            .padding(6)
        }
        .frame(maxWidth: .infinity, minHeight: wide ? 96 : 160)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0xFBF6E9)))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.woodDark.opacity(0.6)))
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
    }

    private var name: some View {
        Text(model.cardName(pile.card))
            .font(.fair(17, relativeTo: .headline))
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.ink)
    }

    private func accessibility(_ card: Card?) -> String {
        var parts = [model.cardName(pile.card)]
        if let note { parts.append(note) }
        if let cost = card?.c { parts.append(cost) }
        if pile.count > 1 { parts.append("\(pile.count)×") }
        return parts.joined(separator: ", ")
    }
}

/// A basic or set-aside pile: small card with name, label and count.
struct SmallPile: View {
    let pile: Pile
    let name: String
    let types: [String]
    let label: String?
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(spacing: 4) {
                HStack(spacing: 0) { ForEach(Array(Theme.band(types).enumerated()), id: \.offset) { $0.element } }
                    .frame(height: 8)
                    .padding(.horizontal, -6)
                    .padding(.top, -6)
                Text(name)
                    .font(.text(13).weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.ink)
                if let label {
                    Text(label).font(.text(11).weight(.semibold)).foregroundStyle(Theme.red)
                }
                Spacer(minLength: 0)
                if pile.count > 1 { PileCount(count: pile.count) }
            }
            .padding(6)
            .frame(width: 84, height: 104)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0xFBF6E9)))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.woodDark.opacity(0.5)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel([name, label, pile.count > 1 ? "\(pile.count)×" : nil].compactMap { $0 }.joined(separator: ", "))
    }
}

/// The cost as a gold coin, with debt and potion beside it.
struct CostCoin: View {
    let card: Card

    var body: some View {
        HStack(spacing: 3) {
            if card.c != nil && (card.coins > 0 || card.dc == nil) {
                Text(card.c ?? "")
                    .font(.fair(17, relativeTo: .subheadline))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Color(hex: 0xE2B63C)))
                    .overlay(Circle().strokeBorder(Theme.woodDark, lineWidth: 1.5))
            }
            if let debt = card.dc {
                Text("\(debt)")
                    .font(.fair(15, relativeTo: .subheadline))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0xB5553A)))
            }
            if card.p != nil {
                Image(systemName: "flask.fill").foregroundStyle(Theme.blue).accessibilityHidden(true)
            }
        }
    }
}

/// How many cards a pile has, as a small wooden disc.
struct PileCount: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(.text(12).weight(.heavy).monospacedDigit())
            .foregroundStyle(Theme.cream)
            .frame(minWidth: 28, minHeight: 28)
            .background(Circle().fill(Theme.wood))
            .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 1.5))
    }
}

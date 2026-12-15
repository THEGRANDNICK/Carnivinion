import SwiftUI

/// Königreich: what do we play tonight? Rough version: one button draws boxes and cards at once.
/// Wheel, box draw, lock / replace / block and results follow (milestone 3).
struct KingdomView: View {
    @Environment(AppModel.self) private var model
    @State private var shownCard: CardKey?

    var body: some View {
        NavigationStack {
            Group {
                if model.playableBoxes.isEmpty {
                    EmptyState(icon: "shippingbox", text: t("noBoxes"), actionTitle: t("goSettings")) {
                        model.tab = .settings
                    }
                } else if let game = model.currentGame {
                    kingdomList(game.kingdom)
                } else {
                    EmptyState(icon: "crown", text: t("kingdomEmpty"))
                }
            }
            .navigationTitle(t("kingdomT"))
            .toolbar {
                if model.currentGame != nil {
                    ToolbarItem(placement: .primaryAction) { sortMenu }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !model.playableBoxes.isEmpty {
                    PrimaryButton(title: t("newKingdom")) { model.drawKingdom() }
                        .background(.bar)
                }
            }
            .sheet(item: $shownCard) { CardSheet(key: $0.id).environment(model) }
            .overlay(alignment: .bottom) { ToastView() }
        }
    }

    private func kingdomList(_ kingdom: Kingdom) -> some View {
        List {
            Section(t("st2")) {
                Text(kingdom.boxes.map(model.boxName).joined(separator: " · "))
                    .foregroundStyle(Palette.textSecondary)
            }
            Section(t("supplyT")) {
                ForEach(sorted(kingdom.piles), id: \.self) { key in
                    cardRow(key, note: key == kingdom.bane ? t("bane") : key == kingdom.army ? t("army") : nil)
                }
            }
            let extras = sorted(kingdom.landscapes) + [kingdom.ally, kingdom.prophecy].compactMap { $0 }
            if !extras.isEmpty {
                Section(t("landTitle")) {
                    ForEach(extras, id: \.self) { key in
                        let target = kingdom.traits[key] ?? (key == "Obelisk" ? kingdom.obelisk : nil)
                        cardRow(key, note: target.map(model.cardName))
                    }
                }
            }
            let aside = [(kingdom.ferry, "ferry"), (kingdom.mouse, "mouse"), (kingdom.river, "river")].compactMap { card, label in
                card.map { ($0, t(label)) }
            }
            if !aside.isEmpty {
                Section(t("setAside")) {
                    ForEach(aside, id: \.0) { card, label in cardRow(card, note: label) }
                }
            }
            if !kingdom.boons.isEmpty {
                Section(t("boonsDeck")) {
                    ForEach(kingdom.boons, id: \.self) { key in cardRow(key) }
                }
            }
            if kingdom.colony || kingdom.shelters {
                Section {
                    if kingdom.colony { Text(t("colonyS")) }
                    if kingdom.shelters { Text(t("sheltersS")) }
                }
            }
        }
    }

    private func cardRow(_ key: String, note: String? = nil) -> some View {
        Button { shownCard = CardKey(id: key) } label: {
            HStack(spacing: 12) {
                if let card = model.data.cards[key] { CostBadge(card: card) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.cardName(key) + (model.currentGame?.kingdom.locked.contains(key) == true ? " 🔒" : ""))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.text)
                    Text(([note].compactMap { $0 } + (model.data.cards[key]?.t ?? []).map(model.typeName)).joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
    }

    private var sortMenu: some View {
        @Bindable var model = model
        return Picker(selection: $model.settings.sort) {
            Text(t("sCost")).tag(CardSort.cost)
            Text(t("sName")).tag(CardSort.name)
            Text(t("sSet")).tag(CardSort.box)
        } label: {
            Label(t("sCost"), systemImage: "arrow.up.arrow.down")
        }
        .pickerStyle(.menu)
    }

    private func sorted(_ keys: [String]) -> [String] {
        keys.sorted { a, b in
            let ra = rank(a), rb = rank(b)
            return ra != rb ? ra < rb : model.cardName(a) < model.cardName(b)
        }
    }

    /// Sort key before the name: cost, nothing, or the box's position in the web app.
    private func rank(_ key: String) -> Int {
        switch model.settings.sort {
        case .cost: return model.data.cards[key]?.costKey ?? 0
        case .name: return 0
        case .box: return model.data.boxes.firstIndex { $0.id == model.data.boxID(of: key) } ?? 999
        }
    }
}

/// A card key that can drive `.sheet(item:)`.
struct CardKey: Identifiable {
    let id: String
}

/// One card in detail: cost, types, box and text.
struct CardSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let key: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let card = model.data.cards[key] {
                        HStack(spacing: 12) {
                            CostBadge(card: card)
                            Text(card.t.map(model.typeName).joined(separator: " · "))
                                .foregroundStyle(Palette.textSecondary)
                        }
                        if let box = model.data.boxID(of: key) {
                            Text(model.boxName(box))
                                .font(.subheadline)
                                .foregroundStyle(Palette.textSecondary)
                        }
                        Text(Lang.plain(Lang.pick(card.d)))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let kingdom = model.currentGame?.kingdom, model.engine().slot(of: key, in: kingdom) != nil {
                        actions(kingdom)
                    }
                }
                .padding(18)
            }
            .navigationTitle(model.cardName(key))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").accessibilityHidden(true) }
                        .accessibilityLabel(t("closeS"))
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// Keep, replace, block: the web app's card sheet actions. Block is destructive and sits last.
    private func actions(_ kingdom: Kingdom) -> some View {
        VStack(spacing: 8) {
            Button(kingdom.locked.contains(key) ? t("unkeep") : t("keep")) { model.toggleLock(key) }
                .buttonStyle(.bordered)
            Button(t("replace")) {
                model.replace(key)
                dismiss()
            }
            .buttonStyle(.bordered)
            Button(model.settings.blocked.contains(key) ? t("unblock") : t("block"), role: .destructive) {
                model.toggleBlock(key)
                dismiss()
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }
}

/// Dark pill above the tab bar, one line, gone after a few seconds (docs/DESIGN.md section 12).
struct ToastView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let text = model.toast {
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Capsule().fill(.black.opacity(0.85)))
                .padding(.horizontal, 18)
                .padding(.bottom, 72)
                .transition(.opacity)
                .task(id: text) {
                    try? await Task.sleep(for: .seconds(4))
                    if model.toast == text { model.toast = nil }
                }
        }
    }
}

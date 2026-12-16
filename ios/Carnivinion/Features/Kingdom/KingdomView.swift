import SwiftUI

/// Königreich: what do we play tonight? Wheel → box toss → the kingdom on the table, like the web app.
struct KingdomView: View {
    @Environment(AppModel.self) private var model
    @Environment(DrawFlow.self) private var flow
    @State private var shownCard: CardKey?
    @State private var listView = false

    var body: some View {
        NavigationStack {
            Group {
                if model.playableBoxes.isEmpty {
                    EmptyState(icon: "shippingbox", text: t("noBoxes"), actionTitle: t("goSettings")) {
                        model.tab = .settings
                    }
                } else {
                    VStack(spacing: 0) {
                        Bunting()
                        StepBar(flow: flow)
                        if flow.stage == .kingdom, listView, let game = model.currentGame {
                            kingdomList(game.kingdom)
                        } else {
                            ScrollView { stage.padding(.bottom, 12) }
                        }
                    }
                    .safeAreaInset(edge: .bottom) { actionBar }
                }
            }
            .background(Palette.ground)
            .navigationTitle(t("kingdomT"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if flow.stage == .kingdom {
                    ToolbarItem(placement: .primaryAction) {
                        Button { listView.toggle() } label: {
                            Image(systemName: listView ? "square.grid.2x2" : "list.bullet").accessibilityHidden(true)
                        }
                        .accessibilityLabel(t(listView ? "vTable" : "vList"))
                    }
                }
            }
            .sheet(item: $shownCard) { CardSheet(key: $0.id).environment(model) }
            .overlay(alignment: .bottom) { ToastView() }
            .sensoryFeedback(.success, trigger: flow.celebration)
            .onChange(of: awake, initial: true) { UIApplication.shared.isIdleTimerDisabled = awake }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        }
    }

    /// Keep the screen lit while the kingdom is on the table, if the setting is on.
    private var awake: Bool { model.settings.keepAwake && flow.stage == .kingdom && model.currentGame != nil }

    @ViewBuilder private var stage: some View {
        switch flow.stage {
        case .wheel: WheelStage(flow: flow)
        case .boxes: BoxStage(flow: flow)
        case .kingdom:
            if let game = model.currentGame {
                KingdomTable(kingdom: game.kingdom, order: sorted, open: { shownCard = CardKey(id: $0) },
                             reroll: { flow.rerollCards() })
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
            }
        }
    }

    /// The buttons of each step, like the web's action bar.
    private var actionBar: some View {
        HStack(spacing: 8) {
            if flow.busy {
                FairButton(title: t("skipAnim"), primary: true) { flow.skipMoment() }
            } else if flow.pending {
                FairButton(title: t("nextS") + " ▸", primary: true) { flow.advanceNow() }
            } else {
                switch flow.stage {
                case .wheel:
                    if flow.pickCount {
                        FairButton(title: t("drawN").replacingOccurrences(of: "{n}", with: "\(flow.pickedCount)"), primary: true) {
                            Task { await flow.usePickedCount() }
                        }
                    } else if flow.count != nil {
                        FairButton(title: t("spinAgain")) { Task { await flow.spin() } }
                        FairButton(title: t("toBoxes"), primary: true) { flow.advanceNow() }
                    } else {
                        FairButton(title: t("spin"), primary: true) { Task { await flow.spin() } }
                    }
                case .boxes:
                    if flow.boxes != nil {
                        FairButton(title: t("drawAgain")) { Task { await flow.tossBoxes() } }
                        FairButton(title: t("toCards"), primary: true) { flow.dealCards() }
                    } else {
                        FairButton(title: t("draw"), primary: true) { Task { await flow.tossBoxes() } }
                    }
                case .kingdom:
                    FairButton(title: t("newRound"), primary: true) { flow.newRound() }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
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
            Section(t("setup")) {
                let table = TableSetup(data: model.data, kingdom: kingdom, players: model.settings.players)
                ForEach(table.notes.map { setupText($0) }, id: \.self) { Text($0) }
                PlayerStepper(onWood: false)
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

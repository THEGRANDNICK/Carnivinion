import SwiftUI
import UIKit

/// Optionen, laid out like the web's settings: a bar of stall buttons for the groups, then wooden panels.
/// Changes apply at once, no "Save". Pictures, rulebooks and friends follow with their features.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var group = "coll"
    /// The group button tapped last: at the end of the page a short group cannot reach the top, so it stays marked.
    @State private var picked: String?
    /// The game's rarer options, folded away (DESIGN §10 "Mehr Optionen").
    @SceneStorage("moreGame") private var moreGame = false
    @Environment(\.lowScreen) private var low

    private let groups = [("coll", "catColl"), ("game", "catGame"), ("cards", "catCards"), ("friends", "podium"), ("app", "catApp")]
    private let themes = ["Attack", "Victory", "Treasure", "Reaction", "Duration", "Night", "Reserve", "Command", "Fate",
                          "Doom", "Liaison", "Omen", "Traveller", "Looter"]

    var body: some View {
        ScrollViewReader { reader in
            VStack(spacing: 0) {
                groupBar(reader)
                ScrollView {
                    VStack(spacing: 0) {
                        section("coll") { collection; promos }
                        section("game") { players; modes; moreOptions }
                        section("cards") {
                            CatalogPanel()
                            blocked
                            GroupTitle(title: t("picturesT"), small: true)
                            PicturesPanel()
                            RulebooksPanel()
                        }
                        section("friends") { podium; FriendsPanel() }
                        section("app") {
                            app
                            GroupTitle(title: t("backupT"), small: true)
                            BackupPanel()
                        }
                        Text("© 2026 Nicolas Vogt · Carnivinion – \(t("rightsReserved"))\n\(t("credit"))")
                            .font(.text(13.5))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                            .halo()
                            .padding(.horizontal, Panel<EmptyView>.textInset)
                            .padding(.top, Theme.Space.xxl)
                    }
                    .padding(.horizontal, Theme.Space.l)
                    .padding(.bottom, Theme.Space.xxl)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                    .background(GeometryReader {
                        Color.clear.preference(key: GroupTops.self, value: ["end": $0.frame(in: .named("panels")).maxY])
                    })
                }
                .fairParallax()
                .scrollDismissesKeyboard(.interactively)
                .coordinateSpace(.named("panels"))
                .background(GeometryReader { Color.clear.preference(key: GroupTops.self, value: ["height": $0.size.height]) })
                .onPreferenceChange(GroupTops.self) { group = current($0) }
            }
        }
    }

    /// The group buttons that stay on top while the panels scroll (web `.setnav`).
    private func groupBar(_ reader: ScrollViewProxy) -> some View {
        // all five in one row when they fit (an iPhone has 6 points too few with the wide margins); scrolling only when not,
        // so no button stands cut off at the edge (owner 2026-12-19)
        ViewThatFits(in: .horizontal) {
            groupButtons(reader, spacing: Theme.Space.s, margin: Theme.Space.l)
            groupButtons(reader, spacing: 6, margin: Theme.Space.s)
            ScrollView(.horizontal, showsIndicators: false) { groupButtons(reader, spacing: Theme.Space.s, margin: Theme.Space.l) }
        }
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        // the marked button stays in sight while the panels scroll
        .onChange(of: group) { withAnimation { reader.scrollTo(group) } }
        .padding(.top, low ? 0 : Theme.Space.garland)
        .background(Theme.sky1)   // the page ground behind the chips, so nothing shows through
    }

    private func groupButtons(_ reader: ScrollViewProxy, spacing: CGFloat, margin: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(groups, id: \.0) { item in
                Button(t(item.1)) {
                    picked = item.0
                    group = item.0
                    // the sections' own ids: the buttons here carry the group names, and the proxy takes the first match
                    withAnimation { reader.scrollTo("section-" + item.0, anchor: .top) }
                }
                .buttonStyle(StallButtonStyle(current: group == item.0))
                .accessibilityAddTraits(group == item.0 ? .isSelected : [])
                .accessibilityIdentifier("group-" + item.0)
            }
        }
        .padding(.horizontal, margin)
        .padding(.vertical, Theme.Space.s)
    }

    private func section(_ id: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(GeometryReader { geo in
            Color.clear.preference(key: GroupTops.self, value: [id: geo.frame(in: .named("panels")).minY])
        })
        .id("section-" + id)
        .padding(.top, id == "coll" ? 0 : Theme.Space.xxl)   // each group starts clear of the one before; outside the id, so a jump lands on the group
    }

    /// The last group whose title has reached the top; at the end of the page the one tapped, if its title shows, else the last.
    private func current(_ tops: [String: CGFloat]) -> String {
        let ids = groups.map(\.0), height = tops["height"] ?? 0
        guard let end = tops["end"], end <= height + 2 else { return ids.last { (tops[$0] ?? .infinity) < 90 } ?? "coll" }
        if let picked, let top = tops[picked], top > -1, top < height { return picked }
        return ids.last ?? "coll"
    }

    // MARK: Collection

    @ViewBuilder private var collection: some View {
        @Bindable var model = model
        Panel {
            PanelRow(title: "") {
                Button(t("selectAll")) { model.settings.owned = Set(model.data.boxes.map(\.id)) }
                    .buttonStyle(StallButtonStyle())
                    .accessibilityIdentifier("selectAll")
                Button(t("selectNone")) { model.settings.owned = [] }.buttonStyle(StallButtonStyle())
            }
            ForEach(model.data.boxes.filter { $0.id != "promo" }) { box in boxRow(box) }
            soonRow
        }
        .boxSheets()
        PanelHint(text: t("collectionHint"))
    }

    /// Every box the same way: name and switch on one line, the edition picker under the name where a box has editions.
    private func boxRow(_ box: Box) -> some View {
        let name = Lang.pick(box.n)
        return VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(spacing: Theme.Space.m) {
                Emblem(box: box.id, size: 36)
                Text(name).font(.text(16.5).weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
                WoodSwitch(isOn: owned(box.id), label: name)
            }
            if box.e.count > 1 && model.settings.owned.contains(box.id) {
                WoodSegment(selection: edition(box), options: [("1", t("ed1")), ("2", t("ed2")), ("b", t("edBoth"))])
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(t("editionOf", ["b": name]))
                    .padding(.leading, 36 + Theme.Space.m)   // under the name
            }
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.s)
        .frame(minHeight: 56)
        .overlay(alignment: .bottom) { DashedLine() }
    }

    /// Arcana, the next box: shown as coming, without a switch, until its cards are in the web's data.
    @ViewBuilder private var soonRow: some View {
        if !model.data.boxes.contains(where: { $0.id == "arcana" }) {
            HStack(spacing: Theme.Space.m) {
                Emblem(box: "arcana", size: 36).saturation(0.4)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Arcana").font(.text(16.5).weight(.semibold))
                    Text(t("soonBox")).font(.text(13)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, Theme.Space.m)
            .padding(.vertical, Theme.Space.s)
            .frame(minHeight: 56)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("soonBox")
        }
    }

    private func owned(_ id: String) -> Binding<Bool> {
        Binding(get: { model.settings.owned.contains(id) },
                set: { if $0 { model.settings.owned.insert(id) } else { model.settings.owned.remove(id) } })
    }

    /// "1", "2" or "b" (both) for a box with two editions; a box missing in `editions` has both.
    private func edition(_ box: Box) -> Binding<String> {
        Binding(get: {
            let eds = model.settings.editions[box.id] ?? Set(box.e.keys)
            return eds.count > 1 ? "b" : eds.first ?? "b"
        }, set: { value in
            model.settings.editions[box.id] = value == "b" ? nil : [value]
        })
    }

    // MARK: Promos

    private var promoCards: [String] {
        let all = model.data.boxes.first { $0.id == "promo" }?.e["1"] ?? []
        return all.filter { ["K", "L"].contains(model.data.cards[$0]?.k) }
            .sorted { model.cardName($0).localizedCompare(model.cardName($1)) == .orderedAscending }
    }

    @ViewBuilder private var promos: some View {
        GroupTitle(title: t("promoCards"), small: true)
        Panel {
            SwitchRow(title: t("allPromos"), emblem: "promo", isOn: Binding(
                get: { model.settings.owned.contains("promo") && Set(promoCards).isSubset(of: chosenPromos) },
                set: { on in
                    model.settings.promos = []
                    if on { model.settings.owned.insert("promo") } else { model.settings.owned.remove("promo") }
                }))
            ForEach(promoCards, id: \.self) { card in
                SwitchRow(title: model.cardName(card), emblem: "promo", isOn: promo(card))
            }
        }
    }

    /// The promos in play: none when the promo box is off, all when the list is empty (like the engine reads it).
    private var chosenPromos: Set<String> {
        guard model.settings.owned.contains("promo") else { return [] }
        return model.settings.promos.isEmpty ? Set(promoCards) : model.settings.promos
    }

    private func promo(_ card: String) -> Binding<Bool> {
        Binding(get: { chosenPromos.contains(card) }, set: { on in
            var chosen = chosenPromos
            if on { chosen.insert(card) } else { chosen.remove(card) }
            if chosen.isEmpty {
                model.settings.owned.remove("promo")
                model.settings.promos = []
            } else {
                model.settings.owned.insert("promo")
                model.settings.promos = chosen.isSuperset(of: promoCards) ? [] : chosen
            }
        })
    }

    // MARK: Game

    @ViewBuilder private var players: some View {
        @Bindable var model = model
        Panel { StepperRow(title: t("players"), value: $model.settings.players, range: 2...6) }
    }

    /// Everything but players and mode, folded away behind a panel row like any other section;
    /// the quick-mode and start switches are gone (their stored values stay).
    @ViewBuilder private var moreOptions: some View {
        Panel {
            Button { withAnimation { moreGame.toggle() } } label: {
                PanelRow(title: t("moreOpts")) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .rotationEffect(.degrees(moreGame ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("moreOpts")
            .accessibilityValue(t(moreGame ? "expanded" : "collapsed"))
        }
        .padding(.top, Theme.Space.xl)
        if moreGame { drawing; kingdomRules; variety }
    }

    /// What is drawn: how many expansions, and the landscapes (owner 2026-12-19: one block per question).
    @ViewBuilder private var drawing: some View {
        @Bindable var model = model
        GroupTitle(title: t("setDraw"), small: true)
        Panel {
            StepperRow(title: t("minBoxes"), value: $model.settings.minBoxes, range: 1...model.settings.maxBoxes)
            StepperRow(title: t("maxBoxes"), value: $model.settings.maxBoxes,
                       range: model.settings.minBoxes...max(model.settings.minBoxes, model.data.boxes.count))
            SwitchRow(title: t("perBox"), isOn: $model.settings.perBox)
        }
        GroupTitle(title: t("landTitle"), small: true)
        Panel {
            StepperRow(title: t("landMax"), value: $model.settings.maxLandscapes, range: 0...4)
            SwitchRow(title: t("landMode"), hint: t("landModeHint"), isOn: $model.settings.landscapeDeck)
        }
    }

    /// The results: asked for after a game, and when a game counts as played; they feed the Podium.
    @ViewBuilder private var podium: some View {
        @Bindable var model = model
        GroupTitle(title: t("podium"), small: true, first: true)
        Panel {
            SwitchRow(title: t("askResT"), hint: t("askResD"), isOn: $model.settings.askRes)
            StepperRow(title: t("playMin"), value: $model.settings.playMin, range: 1...20)
        }
    }

    @ViewBuilder private var modes: some View {
        @Bindable var model = model
        GroupTitle(title: t("modeTitle"), small: true)
        Panel {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Theme.Space.m)], spacing: Theme.Space.m) {
                ForEach(GameMode.ids, id: \.self) { id in modeCard(id) }
            }
            .padding(Theme.Space.m)
            if model.settings.mode == "custom" {
                DashedLine()
                WrapLayout(spacing: Theme.Space.s) {
                    ForEach(themeCounts, id: \.0) { item in
                        let (type, count) = item
                        let on = model.settings.customTypes.contains(type)
                        Button {
                            if on { model.settings.customTypes.removeAll { $0 == type } } else { model.settings.customTypes.append(type) }
                        } label: {
                            Text("\(model.typeName(type)) ").bold() + Text("\(count)").font(.text(12)).foregroundStyle(.secondary)
                        }
                        .woodChip(on: on)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(Theme.Space.m)
            }
        }
        PanelHint(text: t("themeHint"))
    }

    private func modeCard(_ id: String) -> some View {
        let on = model.settings.mode == id
        return Button { model.settings.mode = id } label: {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(t("mode.\(id).n")).font(.card(17.5))
                Text(t("mode.\(id).d")).font(.text(13)).opacity(0.85).multilineTextAlignment(.leading)
            }
            .foregroundStyle(on ? Color.white : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
            .padding(Theme.Space.m)
            .background(RoundedRectangle(cornerRadius: 8).fill(on ? AnyShapeStyle(LinearGradient(
                colors: [Color(hex: 0xB8423A), Color(hex: 0x8E2723)], startPoint: .top, endPoint: .bottom))
                : AnyShapeStyle(Theme.lightWood)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? Theme.gold : .clear, lineWidth: 2))
            .shadow(color: .black.opacity(0.35), radius: 2, y: 2)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The card types the custom mode can ask for, with how many owned kingdom cards have them.
    private var themeCounts: [(String, Int)] {
        let owned = Set(model.playableBoxes)
        let cards = Set(model.data.boxes.filter { owned.contains($0.id) }.flatMap { $0.e.values.flatMap { $0 } })
            .compactMap { model.data.cards[$0] }.filter { $0.k == "K" }
        return themes.map { type in (type, cards.filter { $0.t.contains(type) }.count) }.filter { $0.1 > 0 }
    }

    /// What the kingdom must or must not have, in one block instead of "Regeln" and "Königreich-Regeln".
    @ViewBuilder private var kingdomRules: some View {
        @Bindable var model = model
        let choices = [(RuleChoice.rule, t("byRule")), (.always, t("always")), (.never, t("never"))]
        GroupTitle(title: t("reqTitle"), small: true)
        Panel {
            PanelRow(title: t("colonyS")) { WoodSegment(selection: $model.settings.colony, options: choices) }
            PanelRow(title: t("sheltersS")) { WoodSegment(selection: $model.settings.shelters, options: choices) }
            SwitchRow(title: t("noAttacks"), isOn: $model.settings.noAttacks)
            SwitchRow(title: t("reactPair"), isOn: $model.settings.reactionWithAttack)
            SwitchRow(title: t("bmDraw"), isOn: $model.settings.bmDraw)
            ForEach(["buy", "village", "trash", "draw", "spread"], id: \.self) { rule in
                SwitchRow(title: t("r_\(rule)"), hint: t("r_\(rule)H"), isOn: Binding(
                    get: { model.settings.rules.contains(rule) },
                    set: { if $0 { model.settings.rules.insert(rule) } else { model.settings.rules.remove(rule) } }))
            }
        }
        PanelHint(text: t("reqHint"))
    }

    /// Cards seen lately wait until every card had its turn.
    @ViewBuilder private var variety: some View {
        GroupTitle(title: t("setVariety"), small: true)
        Panel { SeenRows() }
    }

    // MARK: Cards

    @ViewBuilder private var blocked: some View {
        GroupTitle(title: t("blocked"), small: true)
        Panel {
            if model.settings.blocked.isEmpty {
                PanelRow(title: "", hint: t("noneBlocked")) { EmptyView() }
            }
            ForEach(model.settings.blocked, id: \.self) { card in
                PanelRow(title: model.cardName(card), emblem: model.boxOf(card)) {
                    Button(t("unblock")) { model.toggleBlock(card) }.buttonStyle(StallButtonStyle())
                }
            }
        }
    }

    // MARK: App

    @ViewBuilder private var app: some View {
        @Bindable var model = model
        // language and sort order are in the header, one tap away; they are not repeated here (owner 2026-12-19)
        GroupTitle(title: t("setView"), small: true, first: true)
        Panel {
            PanelRow(title: t("theme")) {
                WoodSegment(selection: $model.settings.appearance,
                            options: [(.auto, t("tAuto")), (.light, t("tLight")), (.dark, t("tDark"))])
            }
            PanelRow(title: t("viewMode")) {
                WoodSegment(selection: $model.settings.listView, options: [(false, t("vTable")), (true, t("vList"))])
            }
            SwitchRow(title: t("wake"), hint: t("wakeHint"), isOn: $model.settings.keepAwake)
        }
        GroupTitle(title: t("setSound"), small: true)
        Panel {
            SwitchRow(title: t("sound"), isOn: $model.settings.sound)
            PanelRow(title: t("volume")) { Slider(value: $model.settings.volume, in: 0...1).tint(Theme.red).frame(width: 160) }
        }
        GroupTitle(title: t("setHelp"), small: true)
        Panel {
            PanelRow(title: t("tutAgain")) {
                Button(t("btnView")) { model.tourAgain = true }.buttonStyle(StallButtonStyle()).accessibilityIdentifier("tourAgain")
            }
        }
    }
}

/// Where each settings group starts in the scrolled panels.
private struct GroupTops: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue()) { $1 }
    }
}

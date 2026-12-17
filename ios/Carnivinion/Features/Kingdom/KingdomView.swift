import PhotosUI
import SwiftUI

/// Königreich: what do we play tonight? Wheel → box toss → the kingdom on the table, like the web app.
struct KingdomView: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(DrawFlow.self) private var flow
    @State private var shownCard: CardKey?
    @Environment(\.scenePhase) private var scenePhase
    @State private var askResult = false
    @State private var askChoice: AskResultSheet.Choice?
    /// The question came from the name at the top: "no" goes to the wheel even in quick mode.
    @State private var askHome = false
    @State private var resultFor: PodiumSheet?
    @State private var fame = false
    @State private var sharing = false
    @Environment(\.verticalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if model.playableBoxes.isEmpty {
                EmptyState(icon: "shippingbox", text: t("noBoxes"), actionTitle: t("goSettings")) {
                    model.tab = .settings
                }
            } else if flow.stage == .kingdom, !flow.picking, model.settings.listView, let game = model.currentGame {
                kingdomList(game.kingdom)
            } else {
                GeometryReader { geo in
                    ScrollView {
                        stage(width: geo.size.width - 32, height: geo.size.height)
                            .padding(.horizontal, 16)
                            .padding(.top, 26)
                            .padding(.bottom, 24)
                    }
                    .fairParallax()
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { if !model.playableBoxes.isEmpty { actionBar } }
        .sheet(item: $shownCard) { CardPager(start: $0.id, keys: $0.all).environment(model).environment(assets) }
        .sensoryFeedback(.success, trigger: flow.celebration)
        .onChange(of: awake, initial: true) { UIApplication.shared.isIdleTimerDisabled = awake }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .task(id: awake || flow.stage == .kingdom) { await countTableTime() }
        // the game on the table was deleted (here or in the history): back to the wheel instead of an empty table
        .onChange(of: model.currentGame == nil, initial: true) { _, gone in
            if gone, flow.stage == .kingdom, !flow.picking { flow.newRound(quick: false) }
        }
        // also when the name was tapped on another tab, which opens this one
        .onChange(of: model.goHome, initial: true) {
            guard model.goHome else { return }
            model.goHome = false
            guard !flow.busy else { return }
            // a game on the table that was played and has no result asks first, as on the website
            if flow.stage == .kingdom, !flow.picking, model.asksForResult {
                askHome = true
                askResult = true
            } else {
                flow.newRound(quick: false)
            }
        }
        .onChange(of: model.openedGame, initial: true) {
            guard model.openedGame != nil else { return }
            flow.showCurrent()
            model.openedGame = nil
        }
        // a small parchment sheet, not a system alert (web `askResult`); the next step waits until it is gone
        .sheet(isPresented: $askResult, onDismiss: {
            switch askChoice {
            case .result: resultFor = model.currentGameID.map { .result($0) }
            case .skip: flow.newRound(quick: !askHome)
            case nil: break
            }
            askChoice = nil
            askHome = false
        }, content: {
            AskResultSheet { askChoice = $0 }.environment(model)
        })
        .sheet(item: $resultFor, onDismiss: { if model.fameNews != nil { fame = true } }, content: { sheet in
            if case .result(let id) = sheet {
                ResultSheet(gameID: id).environment(model).overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
            }
        })
        .sheet(isPresented: $sharing) {
            if let kingdom = model.currentGame?.kingdom { ShareSheet(kingdom: kingdom).environment(model) }
        }
        .sheet(isPresented: $fame, onDismiss: { model.fameNews = nil }, content: {
            if let news = model.fameNews { FameSheet(leader: news.leader, gained: news.gained) {} }
        })
    }

    /// Every 15 seconds with the kingdom in front of the players, like the web; background time does not count.
    private func countTableTime() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(15))
            if !Task.isCancelled, scenePhase == .active, flow.stage == .kingdom, !flow.picking { model.tablePassed(seconds: 15) }
        }
    }

    /// Keep the screen lit while the kingdom is on the table, if the setting is on.
    private var awake: Bool { model.settings.keepAwake && flow.stage == .kingdom && model.currentGame != nil }

    @ViewBuilder private func stage(width: CGFloat, height: CGFloat) -> some View {
        switch flow.stage {
        case .wheel: WheelStage(flow: flow, height: height, width: width)
        case .boxes: BoxStage(flow: flow)
        case .kingdom:
            if flow.picking {
                PickStage(flow: flow, width: width) { shownCard = CardKey(id: $0) }
            } else if let game = model.currentGame {
                VStack(spacing: 0) {
                    roundRow(game.kingdom).padding(.top, 8)
                    if game.kingdom.shared { PanelHint(text: t("sharedKingdom")) }
                    KingdomTable(kingdom: game.kingdom, width: width, order: sorted,
                                 open: { shownCard = CardKey(id: $0, all: tableKeys(game.kingdom)) },
                                 reroll: { flow.rerollCards() })
                    copyLine.padding(.top, 40)
                }
            }
        }
    }

    /// The boxes in play, the mode sign and the sort switch above the table (web `.roundrow`).
    private func roundRow(_ kingdom: Kingdom) -> some View {
        @Bindable var model = model
        var boxes: [String] = []
        for key in kingdom.supply + kingdom.landscapes {
            if let box = model.data.boxID(of: key), !boxes.contains(box) { boxes.append(box) }
        }
        return HStack(spacing: 8) {
            ForEach(boxes.isEmpty ? kingdom.boxes : boxes, id: \.self) { box in
                Emblem(box: box, size: 40)
            }
            ModePlaque(kingdom: kingdom)
            Spacer(minLength: 0)
            WoodSegment(selection: $model.settings.sort, options: [(.cost, t("sCost")), (.name, t("sName")), (.box, t("sSet"))])
                .accessibilityLabel(t("sortShort"))
        }
        .boxSheets()
    }

    /// The owner's line and the data credits under the table (web `.copyline`).
    private var copyLine: some View {
        (Text("© 2026 Nicolas Vogt · Carnivinion\n").fontWeight(.bold) + Text(t("credit")))
            .font(.text(14))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.surface.opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.wood, lineWidth: 1.5))
    }

    /// The tent buttons of each step, like the web's action bar.
    private var actionBar: some View {
        HStack(alignment: .bottom, spacing: 14) {
            if flow.busy {
                TentButton(title: t("skipAnim"), primary: true) { flow.skipMoment() }
            } else if flow.pending {
                TentButton(title: t("nextS") + " ▸", primary: true) { flow.advanceNow() }
            } else {
                switch flow.stage {
                case .boxes where flow.manual:
                    let none = (flow.boxes ?? []).isEmpty
                    TentButton(title: t("toWheel"), id: "toWheel") { flow.go(to: .wheel) }
                    // the boxes are tapped by default now, so dealing the cards at random is the main way on
                    TentButton(title: t("pickCards")) { flow.toPick() }.disabled(none).grayscale(none ? 1 : 0)
                    TentButton(title: t("randomCards"), primary: true) { flow.dealCards() }.disabled(none).grayscale(none ? 1 : 0)
                case .kingdom where flow.picking:
                    TentButton(title: t("fillRest")) { flow.finishPick(fill: true) }
                    TentButton(title: "\(t("doneN")) \(flow.picks.count)/10", primary: true) { flow.finishPick(fill: false) }
                        .disabled(flow.picks.count < 10).grayscale(flow.picks.count < 10 ? 1 : 0)
                case .wheel:
                    if flow.pickCount {
                        TentButton(title: t("manualS")) { flow.startManual() }
                        TentButton(title: t("drawN").replacingOccurrences(of: "{n}", with: "\(flow.pickedCount)"), primary: true) {
                            Task { await flow.usePickedCount() }
                        }
                    } else if flow.count != nil {
                        TentButton(title: t("manualS")) { flow.startManual() }
                        TentButton(title: t("spinAgain")) { Task { await flow.spin() } }
                        TentButton(title: t("toBoxes"), primary: true) { flow.advanceNow() }
                    } else {
                        TentButton(title: t("manual")) { flow.startManual() }
                        TentButton(title: t("spin"), primary: true) { Task { await flow.spin() } }
                    }
                case .boxes:
                    if flow.boxes != nil {
                        TentButton(title: t("drawAgain")) { Task { await flow.tossBoxes() } }
                        TentButton(title: t("toCards"), primary: true) { flow.dealCards() }
                    } else {
                        TentButton(title: t("manual")) { flow.startManual() }
                        TentButton(title: t("draw"), primary: true) { Task { await flow.tossBoxes() } }
                    }
                case .kingdom:
                    TentButton(title: t("result")) { resultFor = model.currentGameID.map { .result($0) } }
                    TentButton(title: t("newRound"), primary: true) {
                        if model.asksForResult { askResult = true } else { flow.newRound() }
                    }
                    TentButton(title: t("share")) { sharing = true }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, sizeClass == .compact ? 4 : 10)   // a phone sideways keeps the room for the stage (#22)
        .frame(maxWidth: .infinity)
        .background(GeometryReader { Color.clear.preference(key: ActionBarHeight.self, value: $0.size.height) })
    }

    private func kingdomList(_ kingdom: Kingdom) -> some View {
        List {
            Section { roundRow(kingdom) }.listRowBackground(Color.clear)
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
        .scrollContentBackground(.hidden)
    }

    private func cardRow(_ key: String, note: String? = nil) -> some View {
        Button { shownCard = CardKey(id: key, all: model.currentGame.map { tableKeys($0.kingdom) } ?? []) } label: {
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

    /// The cards on the table in the order they lie, to swipe through in the card view.
    private func tableKeys(_ kingdom: Kingdom) -> [String] {
        sorted(kingdom.piles) + sorted(kingdom.landscapes) + [kingdom.ally, kingdom.prophecy].compactMap { $0 }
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
    /// The cards to swipe through; empty for one card alone.
    var all: [String] = []
}

/// The card view, swiped sideways to the next card on the table.
struct CardPager: View {
    @State private var current: String
    let keys: [String]

    init(start: String, keys: [String]) {
        _current = State(initialValue: start)
        self.keys = keys.contains(start) ? keys : [start]
    }

    var body: some View {
        TabView(selection: $current) {
            ForEach(keys, id: \.self) { CardSheet(key: $0).tag($0) }
        }
        .tabViewStyle(.page(indexDisplayMode: keys.count > 1 ? .automatic : .never))
        .presentationBackground(Theme.surface)
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .presentationDetents([.large])
    }
}

/// One card in detail: its picture, cost, types, box and text, the wiki and the box's rulebook.
struct CardSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(\.dismiss) private var dismiss
    let key: String
    @State private var picked: PhotosPickerItem?
    @State private var rulebook: RulebookKey?
    /// A member of the card's group, tapped under "Part of".
    @State private var member: CardKey?
    @State private var choosing = false
    @State private var chosen: String?
    /// The pile's picture swiped to; the photo buttons are for it.
    @State private var shown: String?
    @State private var camera = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    gallery
                    if let card = model.data.cards[key] {
                        HStack(spacing: 12) {
                            CostBadge(card: card)
                            Text(card.t.map(model.typeName).joined(separator: " · "))
                                .foregroundStyle(Palette.textSecondary)
                        }
                        // the box and the name in the other language (web `.sub`)
                        let other: String? = card.n.count > 1 ? card.n[1 - Lang.index] : nil
                        let named: [String] = [model.data.boxID(of: key).map(model.boxName),
                                               other.flatMap { $0 == model.cardName(key) ? nil : "(\($0))" }].compactMap { $0 }
                        if !named.isEmpty {
                            Text(named.joined(separator: " "))
                                .font(.subheadline)
                                .foregroundStyle(Palette.textSecondary)
                        }
                        Text(Lang.plain(Lang.pick(card.d)))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        extras(card)
                        links(card)
                    }
                    photoButtons
                    if let kingdom = model.currentGame?.kingdom, model.engine().slot(of: key, in: kingdom) != nil {
                        actions(kingdom)
                    }
                }
                .padding(18)
                .padding(.bottom, 64)   // room for the page dots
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
        .overlay(alignment: .bottom) { ToastView(announce: false) }
    }

    /// The extra rules folded away, and the other cards of its group (web `details`, `partOf`).
    @ViewBuilder private func extras(_ card: Card) -> some View {
        let rules = card.x ?? []
        let localized = Lang.index < rules.count ? rules[Lang.index] : nil
        if let extra = [localized, rules.first ?? nil].compactMap({ $0 }).first(where: { !$0.isEmpty }) {
            DisclosureGroup(t("details")) {
                Text(Lang.plain(extra)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
            }
            .tint(Theme.text)
        }
        let members = card.g.flatMap { model.data.groups[$0] }?.filter { $0 != key && model.data.cards[$0] != nil } ?? []
        if !members.isEmpty {
            Text(t("partOf") + ":").font(.text(15).weight(.bold)).padding(.top, 4)
            WrapLayout(spacing: 8, lineSpacing: 8, leading: true) {
                ForEach(members, id: \.self) { other in
                    Button(model.cardName(other)) { member = CardKey(id: other) }.woodChip()
                }
            }
            .sheet(item: $member) { CardPager(start: $0.id, keys: []).environment(model).environment(assets) }
        }
    }

    /// The Dominion Strategy wiki page and, when imported, the box's rulebook (owned edition first).
    @ViewBuilder private func links(_ card: Card) -> some View {
        let english = (card.n.first ?? nil) ?? key
        if let url = URL(string: "https://wiki.dominionstrategy.com/index.php/"
            + (english.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "")) {
            Link(t("wiki"), destination: url).font(.text(15).weight(.semibold))
        }
        if let box = model.data.boxID(of: key),
           let edition = Assets.editions(owned: model.settings.editions[box]).first(where: { assets.keys.contains("rule:\(box):\($0)") }) {
            Button("\(t("rulebook")) \(model.boxName(box))") { rulebook = RulebookKey(id: "rule:\(box):\(edition)") }
                .font(.text(15).weight(.semibold))
                .sheet(item: $rulebook) { RulebookView(key: $0.id) }
        }
    }

    /// A pile's cards (web `photoItems`): the card itself, or the pile's own picture and its cards.
    private var items: [String] { model.data.photoItems(key, hasPicture: assets.keys.contains) }
    private var target: String {
        let items = items
        return shown.flatMap { items.contains($0) ? $0 : nil } ?? items.first ?? key
    }

    /// "Knights#Dame Anna" is shown as "Dame Anna" (web `itemName`).
    private func name(_ item: String) -> String {
        item.contains("#") ? String(item.split(separator: "#").last ?? "") : model.cardName(item)
    }

    /// The card's picture, or a pile's pictures to swipe through with the shown one's text (web `.pgal`).
    @ViewBuilder private var gallery: some View {
        let items = items, target = target
        if items.count > 1 {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(items, id: \.self) { picture($0).containerRelativeFrame(.horizontal) }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $shown)
            .scrollIndicators(.hidden)
            .frame(height: 360)
            Text(verbatim: "\(name(target)) · \((items.firstIndex(of: target) ?? 0) + 1) / \(items.count)")
                .font(.subheadline)
                .foregroundStyle(Palette.textSecondary)
                .frame(maxWidth: .infinity)
            if target != key, let card = model.data.cards[target] {
                Text(Lang.plain(Lang.pick(card.d))).frame(maxWidth: .infinity, alignment: .leading)
            }
        } else if let photo = assets.image(key) {
            Image(uiImage: photo).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity, maxHeight: 420)
                .accessibilityLabel(model.cardName(key))
        }
    }

    /// One picture of a pile; a camera sign and the name while it has none (web `.nophoto`).
    @ViewBuilder private func picture(_ item: String) -> some View {
        if let photo = assets.image(item) {
            Image(uiImage: photo).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel(name(item))
        } else {
            VStack(spacing: 8) {
                Image(systemName: "camera").font(.largeTitle).accessibilityHidden(true)
                Text(name(item)).font(.text(17).weight(.bold))
            }
            .foregroundStyle(Palette.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.softFill, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    /// Take or pick a picture for the card (or the pile's card swiped to), or remove it
    /// (web `addPhoto`, `replacePhoto`, `fromGallery`, `removePhoto`).
    private var photoButtons: some View {
        let target = target, has = assets.keys.contains(target)
        return WrapLayout(spacing: 8, lineSpacing: 8, leading: true) {
            if CameraPicker.available {
                Button { camera = true } label: {
                    Label(t(has ? "replacePhoto" : "addPhoto") + (items.count > 1 ? " – " + name(target) : ""), systemImage: "camera")
                }
            }
            PhotosPicker(selection: $picked, matching: .images) { Text(t("fromGallery")) }
            if has {
                Button(t("removePhoto")) { assets.remove(target) }.buttonStyle(StallButtonStyle(danger: true))
            }
        }
        .buttonStyle(StallButtonStyle())
        .camera(isPresented: $camera) { save($0, for: target) }
        .onChange(of: picked) {
            guard let picked else { return }
            Task {
                if let data = try? await picked.loadTransferable(type: Data.self) { save(data, for: target) }
                self.picked = nil
            }
        }
    }

    private func save(_ data: Data, for item: String) {
        Task {
            if !(await assets.putPicture(data, for: item)) { model.toast = t("rCorrupt") }
        }
    }

    /// Keep, replace, block: the web app's card sheet actions. Block is destructive and sits last.
    private func actions(_ kingdom: Kingdom) -> some View {
        VStack(spacing: 8) {
            Button(kingdom.locked.contains(key) ? t("unkeep") : t("keep")) { model.toggleLock(key) }
                .buttonStyle(StallButtonStyle())
            HStack(spacing: 8) {
                Button(t("replace")) {
                    model.replace(key)
                    dismiss()
                }
                Button(t("replaceWith")) { choosing = true }
            }
            .buttonStyle(StallButtonStyle())
            .sheet(isPresented: $choosing, onDismiss: {
                guard let chosen else { return }
                self.chosen = nil
                model.replace(key, with: chosen)
                dismiss()
            }, content: {
                ReplacePicker(key: key) { chosen = $0 }.environment(model).environment(assets)
            })
            Button(model.settings.blocked.contains(key) ? t("unblock") : t("block"), role: .destructive) {
                model.toggleBlock(key)
                dismiss()
            }
            .buttonStyle(StallButtonStyle(danger: true))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }
}

/// How tall Königreich's action bar is, so the toast sits above it.
struct ActionBarHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A dark wooden sign above the tab bar, gone after a few seconds (docs/DESIGN.md section 12); VoiceOver reads it out.
struct ToastView: View {
    @Environment(AppModel.self) private var model
    var announce = true

    var body: some View {
        if let text = model.toast {
            Text(text)
                .font(.text(16, relativeTo: .subheadline).weight(.bold))
                .foregroundStyle(Theme.cream)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.woodDark))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.gold, lineWidth: 1.5))
                .shadow(color: .black.opacity(0.3), radius: 4, y: 3)
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
                .transition(.opacity)
                .task(id: text) {
                    if announce { AccessibilityNotification.Announcement(text).post() }
                    try? await Task.sleep(for: .seconds(4))
                    if model.toast == text { model.toast = nil }
                }
        }
    }
}

/// "Who won the last game?" before a new round: enter the result, or go on without one (web `askResult`).
struct AskResultSheet: View {
    enum Choice { case result, skip }
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let choose: (Choice) -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "crown.fill").font(.system(size: 30)).foregroundStyle(Theme.gold).accessibilityHidden(true)
            Text(t("askResT")).font(.fair(24)).multilineTextAlignment(.center)
            Text(t("askResD")).font(.text(15)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            Button(t("askResYes")) { pick(.result) }.buttonStyle(StallButtonStyle(current: true))
            Button(t("askResNo")) { pick(.skip) }.buttonStyle(StallButtonStyle()).accessibilityIdentifier("askResNo")
            Button(t("askResNever")) {
                model.settings.askRes = false
                pick(.skip)
            }
            .font(.text(14))
            .foregroundStyle(Theme.muted)
            .frame(minHeight: 44)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .foregroundStyle(Theme.text)
        .presentationDetents([.medium])
        .presentationBackground(Theme.surface)
    }

    private func pick(_ choice: Choice) {
        choose(choice)
        dismiss()
    }
}


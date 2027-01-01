import SwiftUI

/// Königreich: what do we play tonight? Wheel → box toss → the kingdom on the table, like the web app.
struct KingdomView: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(DrawFlow.self) private var flow
    @Environment(TableSession.self) private var table
    @State private var shownCard: CardKey?
    @Namespace private var zoom
    @Environment(\.scenePhase) private var scenePhase
    @State private var askResult = false
    @State private var askChoice: AskResultSheet.Choice?
    /// The question came from the "Go" in the tab bar: "no" deals the new kingdom at once.
    @State private var askDeal = false
    /// The game the question is about: a friend may deal a new one meanwhile (SharePlay).
    @State private var askedGame: UUID?
    @State private var askSure = false
    @State private var resultFor: PodiumSheet?
    @State private var fame = false
    @State private var sharing = false
    @State private var wishing = false
    @State private var wishText = ""
    /// The kingdom found for the wish, dealt once its sheet is gone, so its piles are seen landing.
    @State private var wished: WishResult?
    /// The action bar's "More ▾" choice sheet is open.
    @State private var moreOpen = false
    @Environment(\.verticalSizeClass) private var sizeClass
    @Environment(\.lowScreen) private var low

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
                        stage(width: geo.size.width - 2 * Theme.Space.l, height: geo.size.height)
                            .padding(.horizontal, Theme.Space.l)
                            .padding(.bottom, Theme.Space.xl)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { if !model.playableBoxes.isEmpty { actionBar } }
        .fairMenu($moreOpen, title: t("more")) { moreChoices }
        .onChange(of: model.moreRequested, initial: true) {
            guard model.moreRequested else { return }
            model.moreRequested = false
            moreOpen = true
        }
        .environment(\.cardZoom, zoom)
        .sheet(item: $shownCard) { CardPager(start: $0.id, keys: $0.all, zoom: zoom, source: $0.source).environment(model).environment(assets) }
        .onChange(of: shownCard == nil) { _, closed in if closed { PileMenu.held = false } }   // the hold that opened a card in the picker is over
        .onChange(of: model.cardRequested, initial: true) {
            if let key = model.cardRequested, model.data.cards[key] != nil { shownCard = CardKey(id: key) }
            model.cardRequested = nil
        }
        .sensoryFeedback(.success, trigger: flow.celebration)
        .onChange(of: awake, initial: true) { UIApplication.shared.isIdleTimerDisabled = awake }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .task(id: awake || flow.stage == .kingdom) { await countTableTime() }
        // the game on the table was deleted (here or in the history): back to the wheel instead of an empty table
        .onChange(of: model.currentGame == nil, initial: true) { _, gone in
            if gone, flow.stage == .kingdom, !flow.picking { flow.newRound() }
        }
        .onChange(of: model.goDeal, initial: true) {
            guard model.goDeal else { return }
            model.goDeal = false
            shownCard = nil   // Siri can deal while a card is open
            let sure = model.goSure
            model.goSure = false
            // asked only when this press deals: a spin or a toss on the way asks nothing, so it is asked once
            if !flow.busy, flow.asksForResult, sure || flow.goDeals {
                askDeal = true
                askSure = sure
                askedGame = model.currentGameID
                askResult = true
            } else {
                go(sure)
            }
        }
        .onChange(of: model.openedGame, initial: true) {
            guard model.openedGame != nil else { return }
            shownCard = nil
            flow.showCurrent()
            model.openedGame = nil
        }
        // a small parchment sheet, not a system alert (web `askResult`); the next step waits until it is gone
        .sheet(isPresented: $askResult, onDismiss: {
            switch askChoice {
            case .result: resultFor = askedGame.map { .result($0) }
            case .skip where model.currentGameID != askedGame: break
            case .skip: if askDeal { go(askSure) } else { flow.newRound() }
            case nil: break
            }
            askChoice = nil
            askDeal = false
        }, content: {
            AskResultSheet { askChoice = $0 }
        })
        .sheet(item: $resultFor, onDismiss: { if model.fameNews != nil { fame = true } }, content: { sheet in
            if case .result(let id) = sheet {
                ResultSheet(gameID: id).environment(model)
                    .onAppear { model.enteringResult = id }
                    .onDisappear { model.enteringResult = nil }
                    .overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
            }
        })
        .sheet(isPresented: $sharing) {
            if let kingdom = model.currentGame?.kingdom { ShareSheet(kingdom: kingdom).environment(model) }
        }
        .sheet(isPresented: $wishing, onDismiss: {
            if let wished { flow.play(wished) }
            wished = nil
        }, content: { WishSheet(text: $wishText) { wished = $0 }.environment(model).environment(assets) })
        .sheet(isPresented: $fame, onDismiss: { model.fameNews = nil }, content: {
            if let news = model.fameNews {
                FameSheet(leader: news.leader, gained: news.gained) {
                    model.fameNews = nil   // read here: the Podium tab would show the news a second time
                    model.tab = .podium
                }
            }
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
        case .boxes: BoxStage(flow: flow) { wishing = true }
        case .kingdom:
            if flow.picking {
                PickStage(flow: flow, width: width) { shownCard = CardKey(id: $0) }
            } else if let game = model.currentGame {
                VStack(spacing: 0) {
                    if game.kingdom.shared { PanelHint(text: t("sharedKingdom")) }
                    // the boxes sit in the roof, the mode hangs under it and the sort flags fly on it (owner 2026-12-19)
                    KingdomTable(kingdom: game.kingdom, boxes: roofBoxes(game.kingdom, held: true), width: width, order: sorted,
                                 open: { shownCard = CardKey(id: $0, all: tableKeys(game.kingdom), source: $1) })
                }
            }
        }
    }

    /// The boxes in play, for the table's roof (web `.roundrow`).
    private func roofBoxes(_ kingdom: Kingdom, held withHeld: Bool = false) -> [String] {
        var boxes: [String] = []
        for key in kingdom.supply + kingdom.landscapes {
            if let box = model.data.boxID(of: key), !boxes.contains(box) { boxes.append(box) }
        }
        // a locked box stays in the roof, crossed out, so a long press there takes it back in; then it stays till the next Go.
        // First, so it is not hidden behind "+n".
        let shown = boxes.isEmpty ? kingdom.boxes : boxes
        guard withHeld else { return shown }
        let held = model.playableBoxes.filter { flow.lockedBoxes.contains($0) || flow.unlockedBoxes.contains($0) }
        return held.filter { !shown.contains($0) } + shown
    }

    private func go(_ sure: Bool) { if sure { flow.dealSure() } else { flow.dealNow() } }

    /// The kingdom's link in the iPhone's share menu at once; its "QR-Code zeigen" opens the sheet with the code
    /// and "Favorit speichern".
    private func shareKingdom() {
        guard let kingdom = model.currentGame?.kingdom,
              let link = URL(string: websiteURL + "#c=" + ShareCode(data: model.data).encode(kingdom)) else { return }
        FairShare.present([link]) { sharing = true }
    }

    /// The tent buttons of each step, like the web's action bar.
    private var actionBar: some View {
        HStack(alignment: .bottom, spacing: Theme.Space.m) {
            // the round Go does the next step everywhere (spin, toss, on to the cards, skip a moment, fill the picks):
            // the tents only offer what Go does not, so no two buttons do the same (owner 2026-12-19)
            if !flow.busy, !flow.pending {
                switch flow.stage {
                case .wheel where !flow.pickCount && flow.count != nil:
                    TentButton(title: t("spinAgain"), id: "spinAgain") { Task { await flow.spin() } }
                case .boxes where !flow.manual && flow.boxes != nil:
                    TentButton(title: t("drawAgain"), id: "drawAgain") { Task { await flow.tossBoxes() } }
                case .kingdom where !flow.picking:
                    TentButton(title: t("result"), id: "result") { resultFor = model.currentGameID.map { .result($0) } }
                default:
                    EmptyView()
                }
            }
        }
        .padding(.horizontal, Theme.Space.l)
        // on the table the tent sits at the trailing edge: out of the column above Go, which re-deals without undo
        .frame(maxWidth: .infinity, alignment: flow.stage == .kingdom && !flow.picking ? .trailing : .center)
        .padding(.top, sizeClass == .compact ? Theme.Space.xs : Theme.Space.s)   // a phone sideways keeps the room for the stage (#22)
        .padding(.bottom, sizeClass == .compact ? Theme.Space.m : Theme.Space.xl)   // above the Go, which stands out of the tab bar
        .frame(maxWidth: .infinity)
        .background(GeometryReader { Color.clear.preference(key: ActionBarHeight.self, value: $0.size.height) })
    }

    /// What "Mehr" in the tab bar offers for the step on screen, then the history and the scanner.
    private var moreChoices: [FairChoice] {
        var choices: [FairChoice] = []
        if !flow.busy, !flow.pending, !(flow.stage == .kingdom && flow.picking) {
            switch flow.stage {
            case .boxes where flow.manual:
                choices = [
                    FairChoice(id: "pickCards", title: t("pickCards"), enabled: !(flow.boxes ?? []).isEmpty) { flow.toPick() },
                    FairChoice(id: "toWheel", title: t("toWheel")) { flow.toWheel() },
                    FairChoice(id: "toTable", title: t("toTable"), enabled: model.currentGame != nil) { flow.showCurrent() }
                ]
            case .wheel, .boxes:
                choices = [FairChoice(id: "manual", title: t("manual")) { flow.startManual() }]
            case .kingdom:
                choices = [
                    FairChoice(id: "share", title: t("share"), enabled: model.currentGame != nil) { shareKingdom() },
                    table.players > 0
                        ? FairChoice(id: "sharePlay", title: t("spLeave"), detail: t("spCount", ["n": "\(table.players)"])) {
                            table.leave()
                        }
                        : FairChoice(id: "sharePlay", title: t("spStart"), detail: t("spStartD"), enabled: model.currentGame != nil) {
                            Task { await table.start() }
                        },
                    FairChoice(id: "toBoxes", title: t("st2")) { flow.startManual() },
                    FairChoice(id: "toWheel", title: t("toWheel")) { flow.toWheel() }
                ]
            }
        }
        return [FairChoice(id: "wish", title: t("wishT"), enabled: !flow.busy) { wishing = true }] + choices
            + [FairChoice(id: "toHistory", title: t("history")) { model.showHistory() },
                          FairChoice(id: "scanItem", title: t("scan")) { model.scanning = true }]
    }

    /// The list view: the kingdom as a compact playset instead of the table.
    private func kingdomList(_ kingdom: Kingdom) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                HStack(spacing: Theme.Space.s) {   // the list has no roof: boxes and mode in a row above it
                    ForEach(roofBoxes(kingdom), id: \.self) { Emblem(box: $0, size: 40) }
                    ModePlaque(kingdom: kingdom)
                    Spacer(minLength: 0)
                }
                .boxSheets()
                Playset(kingdom: kingdom, order: sorted) { shownCard = CardKey(id: $0, all: tableKeys(kingdom)) }
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.top, Theme.Space.garland)   // below the bunting, like the table
            .padding(.bottom, Theme.Space.xl)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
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
    /// The pile it zooms out of, when the card lies on the table twice (Copper in the supply and the starting deck).
    var source: String?
}

/// The card view, swiped sideways to the next card on the table.
struct CardPager: View {
    @State private var current: String
    let keys: [String]
    let zoom: Namespace.ID?
    private let start: String
    private let source: String?

    init(start: String, keys: [String], zoom: Namespace.ID? = nil, source: String? = nil) {
        (self.zoom, self.start, self.source) = (zoom, start, source)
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
        .modifier(ZoomTarget(key: current == start ? source ?? start : current, zoom: zoom))   // back into the card swiped to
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack { sign }
            .animation(.easeOut(duration: 0.2), value: model.toast)
            .shakes(model.warnings)
    }

    @ViewBuilder private var sign: some View {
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
                .transition(reduceMotion ? .opacity : .popUp)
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    let choose: (Choice) -> Void

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            Image(systemName: "crown.fill").font(.system(size: 30)).foregroundStyle(Theme.gold).accessibilityHidden(true)
            Text(t("askResT")).font(.fair(24)).multilineTextAlignment(.center)
            Button(t("askResYes")) { pick(.result) }.buttonStyle(StallButtonStyle(current: true))
            Button(t("skipShort")) { pick(.skip) }.buttonStyle(StallButtonStyle()).accessibilityIdentifier("askResNo")
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity)
        .foregroundStyle(Theme.text)
        .modifier(LargeTextScroll())
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium])
        .presentationBackground(Theme.surface)
    }

    private func pick(_ choice: Choice) {
        choose(choice)
        dismiss()
    }
}


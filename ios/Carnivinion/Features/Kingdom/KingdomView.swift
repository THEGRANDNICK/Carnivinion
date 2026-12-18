import SwiftUI

/// Königreich: what do we play tonight? Wheel → box toss → the kingdom on the table, like the web app.
struct KingdomView: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(DrawFlow.self) private var flow
    @Environment(FriendsSync.self) private var friends
    @State private var shownCard: CardKey?
    @Environment(\.scenePhase) private var scenePhase
    @State private var askResult = false
    @State private var askChoice: AskResultSheet.Choice?
    /// The question came from the "Go" in the tab bar: "no" deals the new kingdom at once.
    @State private var askDeal = false
    @State private var scanning = false
    @State private var resultFor: PodiumSheet?
    @State private var fame = false
    @State private var sharing = false
    /// The action bar's "More ▾" choice sheet is open.
    @State private var moreOpen = false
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
                        stage(width: geo.size.width - 2 * Theme.Space.l, height: geo.size.height)
                            .padding(.horizontal, Theme.Space.l)
                            .padding(.bottom, Theme.Space.xl)
                    }
                    .fairParallax()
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
        .sheet(item: $shownCard) { CardPager(start: $0.id, keys: $0.all).environment(model).environment(assets) }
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
        // also when the name was tapped on another tab, which opens this one
        .onChange(of: model.goHome, initial: true) {
            guard model.goHome else { return }
            model.goHome = false
            guard !flow.busy else { return }
            // a game on the table that was played and has no result asks first, as on the website
            if flow.asksForResult {
                askResult = true
            } else {
                flow.newRound()
            }
        }
        .onChange(of: model.goDeal, initial: true) {
            guard model.goDeal else { return }
            model.goDeal = false
            if !flow.busy, flow.asksForResult {
                askDeal = true
                askResult = true
            } else {
                flow.dealNow()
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
            case .skip: if askDeal { flow.dealNow() } else { flow.newRound() }
            case nil: break
            }
            askChoice = nil
            askDeal = false
        }, content: {
            AskResultSheet { askChoice = $0 }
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
            if let news = model.fameNews {
                FameSheet(leader: news.leader, gained: news.gained) {
                    model.fameNews = nil   // read here: the Podium tab would show the news a second time
                    model.tab = .podium
                }
            }
        })
        .sheet(isPresented: $scanning) { scanSheet }
    }

    /// Scannen, out of the tab bar: over the box grid or the table, closed by ✕ or once a code is taken.
    private var scanSheet: some View {
        ScanView()
            .background(FairBackground(tilts: false))   // the fairground behind already tilts
            .overlay(alignment: .topTrailing) {
                Button { scanning = false } label: {
                    Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).accessibilityHidden(true)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Theme.surface))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.redText)   // red like every sheet's ✕
                .accessibilityLabel(t("closeS"))
                .accessibilityIdentifier("closeScan")
                .padding(Theme.Space.m)
            }
            .overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
            .environment(model)
            .environment(friends)
            .environment(assets)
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
                    roundRow(game.kingdom).padding(.top, StageTitle.top)   // under the garland, like a stage's title
                    if game.kingdom.shared { PanelHint(text: t("sharedKingdom")) }
                    KingdomTable(kingdom: game.kingdom, width: width, order: sorted,
                                 open: { shownCard = CardKey(id: $0, all: tableKeys(game.kingdom)) })
                }
            }
        }
    }

    /// The boxes in play and the mode sign above the table (web `.roundrow`); the sort is in Optionen.
    private func roundRow(_ kingdom: Kingdom) -> some View {
        var boxes: [String] = []
        for key in kingdom.supply + kingdom.landscapes {
            if let box = model.data.boxID(of: key), !boxes.contains(box) { boxes.append(box) }
        }
        return HStack(spacing: Theme.Space.s) {
            ForEach(boxes.isEmpty ? kingdom.boxes : boxes, id: \.self) { box in
                Emblem(box: box, size: 40)
            }
            ModePlaque(kingdom: kingdom)
            Spacer(minLength: 0)
        }
        .boxSheets()
    }

    /// The tent buttons of each step, like the web's action bar.
    private var actionBar: some View {
        HStack(alignment: .bottom, spacing: Theme.Space.m) {
            if flow.busy {
                TentButton(title: t("skipAnim"), id: "skipMoment") { flow.skipMoment() }   // a plain tent: skipping is no main action
            } else if flow.pending {
                TentButton(title: t("nextS") + " ▸", primary: true) { flow.advanceNow() }
            } else {
                switch flow.stage {
                case .boxes where flow.manual:
                    EmptyView()   // the round Go in the tab bar deals the cards of the tapped boxes; the rest is in "Mehr"
                case .kingdom where flow.picking:
                    TentButton(title: t("fillRest")) { flow.finishPick(fill: true) }
                    TentButton(title: "\(t("doneN")) \(flow.picks.count)/10", primary: true) { flow.finishPick(fill: false) }
                        .disabled(flow.picks.count < 10).grayscale(flow.picks.count < 10 ? 1 : 0)
                case .wheel:
                    if flow.pickCount {
                        TentButton(title: t("drawN").replacingOccurrences(of: "{n}", with: "\(flow.pickedCount)"), primary: true) {
                            Task { await flow.usePickedCount() }
                        }
                    } else if flow.count != nil {
                        TentButton(title: t("spinAgain")) { Task { await flow.spin() } }
                        TentButton(title: t("toBoxes"), primary: true) { flow.advanceNow() }
                    } else {
                        TentButton(title: t("spin"), primary: true) { Task { await flow.spin() } }
                    }
                case .boxes:
                    if flow.boxes != nil {
                        TentButton(title: t("drawAgain")) { Task { await flow.tossBoxes() } }
                        TentButton(title: t("toCards"), primary: true) { flow.dealCards() }
                    } else {
                        TentButton(title: t("draw"), primary: true) { Task { await flow.tossBoxes() } }
                    }
                case .kingdom:
                    TentButton(title: t("result"), id: "result") { resultFor = model.currentGameID.map { .result($0) } }
                }
            }
        }
        .padding(.horizontal, Theme.Space.l)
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
                    FairChoice(id: "share", title: t("share"), enabled: model.currentGame != nil) { sharing = true },
                    FairChoice(id: "toBoxes", title: t("st2")) { flow.startManual() },
                    FairChoice(id: "toWheel", title: t("toWheel")) { flow.toWheel() }
                ]
            }
        }
        return choices + [FairChoice(id: "toHistory", title: t("history")) { model.showHistory() },
                          FairChoice(id: "scanItem", title: t("scan")) { scanning = true }]
    }

    /// The list view: the kingdom as a compact playset instead of the table.
    private func kingdomList(_ kingdom: Kingdom) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                roundRow(kingdom)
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
        .presentationDetents([.medium])
        .presentationBackground(Theme.surface)
    }

    private func pick(_ choice: Choice) {
        choose(choice)
        dismiss()
    }
}


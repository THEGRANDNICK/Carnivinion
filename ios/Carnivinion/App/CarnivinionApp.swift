import SwiftUI

@main
struct CarnivinionApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model: AppModel
    @State private var flow: DrawFlow
    @State private var table: TableSession
    @State private var assets = Assets()
    @State private var friends = FriendsSync()
    /// The splash at start; UI tests skip it with the tour (`-noTour`), so nothing covers the tabs.
    @State private var splash = !ProcessInfo.processInfo.arguments.contains("-noTour")

    init() {
        Theme.registerFonts()
        let model = AppModel()
        AppModel.live = model
        model.splashDone = ProcessInfo.processInfo.arguments.contains("-noTour")
        _model = State(initialValue: model)
        let flow = DrawFlow(model: model)
        _flow = State(initialValue: flow)
        _table = State(initialValue: TableSession(model: model, flow: flow))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modifier(SharedTableHost(model: model, table: table))
                .environment(model)
                .environment(flow)
                .environment(table)
                .environment(assets)
                .environment(friends)
                .overlay {
                    if splash { SplashView { splash = false; model.splashDone = true } }
                }
        }
    }
}

/// iOS wakes the app when picture-pack downloads finished while it was away (`PackDownloads`).
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        PackDownloads.shared.finishEvents = completionHandler
        _ = PackDownloads.shared.session   // joins the session again, so its events arrive
    }
}

/// Imports picture packs that arrived without a load waiting for them (`PackDownloads`).
@MainActor private func importArrived(_ friends: FriendsSync, _ model: AppModel, _ assets: Assets) {
    guard friends.progress == nil, !PackDownloads.waiting().isEmpty else { return }
    Task {
        let done = await friends.importWaiting(model, assets: assets)
        FairAudio.shared.fanfare()
        model.toast = t("assetsDone", ["n": "\(done.new)", "u": "\(done.updated)"])
    }
}

/// The places of docs/DESIGN.md section 3, framed like the web app: the fairground behind, the header on top,
/// the wooden-edged tab bar at the bottom.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(FriendsSync.self) private var friends
    @Environment(Assets.self) private var assets
    @Environment(\.scenePhase) private var phase
    @State private var actionBar: CGFloat = 0
    /// The tab bar steps aside while the keyboard is up, instead of riding on top of it.
    @State private var keyboard = false
    /// The window is under 600 points high or wider than tall (iPad across): the header, roof and titles shrink (see `lowScreen`).
    @State private var low = false
    /// A sync or results link from outside, waiting for "yes".
    @State private var askedLink: String?

    var body: some View {
        ZStack {
            FairBackground()
            switch model.tab {
            case .kingdom: KingdomView()
            case .podium: PodiumView()
            case .history: HistoryView()
            case .settings: SettingsView()
            }
        }
        .onPreferenceChange(ActionBarHeight.self) { actionBar = $0 }
        .overlay(alignment: .bottom) { ToastView().padding(.bottom, model.tab == .kingdom ? actionBar : 0) }
        .safeAreaInset(edge: .top, spacing: 0) { FairHeader() }
        .safeAreaInset(edge: .bottom, spacing: 0) { if !keyboard { FairTabBar() } }
        // only a keyboard that really covers the screen hides the bar; a hardware keyboard's shortcut bar (about 55 points) does not
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            // no frame, or a floating or split iPad keyboard that does not reach the bottom edge, is no keyboard here
            let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .null
            let screen = UIScreen.main.bounds.height
            keyboard = !end.isEmpty && end.maxY >= screen - 1 && end.minY < screen - 100
        }
        .onChange(of: phase, initial: true) {
            guard phase == .active else { return }
            keyboard = false
            // picture packs that arrived while the app was away or ended; a running load imports its own
            PackDownloads.shared.idle = { [friends, model, assets] in importArrived(friends, model, assets) }
            _ = PackDownloads.shared.session
            importArrived(friends, model, assets)
        }
        .environment(\.lowScreen, low)
        .background(GeometryReader { geo in
            Color.clear.onChange(of: geo.size, initial: true) { low = geo.size.height < 600 || geo.size.width > geo.size.height }
        }.ignoresSafeArea())
        .id(model.settings.language)   // every text is read again in the new language
        .environment(\.locale, Locale(identifier: Lang.code))
        .font(.text(17))
        .tint(Theme.redText)   // the lighter red at night, or links and controls sink into the dark
        .preferredColorScheme(model.settings.appearance.colorScheme)
        .onChange(of: model.settings) { model.saveSoon() }
        .onChange(of: model.history) { model.saveSoon() }
        .onChange(of: model.seen) { model.saveSoon() }
        .onChange(of: model.settings, initial: true) { syncAudio() }
        .onChange(of: phase) { FairAudio.shared.setActive(phase == .active) }
        // joining a sync or merging results from outside asks first: any app or page can open such a link
        .onOpenURL { url in
            // the "Card" widget: carnivinion://card?k=<card key> opens that card
            if url.host() == "card", let key = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "k" })?.value {
                model.tab = .kingdom
                model.cardRequested = key
                return
            }
            let text = url.absoluteString
            let asks = ShareCode.value(of: "y", in: text) != nil || ShareCode.value(of: "s", in: text) != nil
            if asks { askedLink = text } else { Task { await openLink(text) } }
        }
        .fairMenu(Binding(get: { askedLink != nil }, set: { if !$0 { askedLink = nil } }), title: t("openLinkAsk")) {
            let text = askedLink
            return [FairChoice(id: "openLinkYes", title: t("openLinkYes")) { if let text { Task { await openLink(text) } } },
                    FairChoice(id: "cancel", title: t("cancel")) {}]
        }
        // the friends' results: shortly after start, and a moment after each change so several go in one write
        .task { model.updateWidget() }   // a fresh install: the widgets get their data before the first save
        // the Card widget shows the players' own card pictures too (#36)
        .task(id: assets.revision) {   // once after an import of hundreds of pictures, not once per picture (#79)
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { await assets.shareWithWidget(emblems: assets.emblemsStale ? Emblem.forWidget(assets) : nil) }
        }
        .task { assets.prefetchEmblems() }
        // the table's pictures are read while the splash shows and right after each deal, before they are scrolled to
        .task(id: model.currentGame?.id) {
            if let kingdom = model.currentGame?.kingdom { assets.prefetch(kingdom.inGame + kingdom.landscapes) }
        }
        .task(id: model.syncWanted) {
            try? await Task.sleep(for: .seconds(model.syncWanted == 0 ? 1.5 : 0.8))
            if !Task.isCancelled { await friends.sync(model) }
        }
        .sheet(isPresented: Binding(get: { !friends.claimable.isEmpty }, set: { if !$0 { friends.claimable = [] } })) {
            ClaimSheet().environment(model).environment(friends)
        }
        // the picture offer waits until "Which device is this?" is answered
        .sheet(isPresented: Binding(get: { friends.offer && friends.claimable.isEmpty }, set: { if !$0 { friends.offer = false } })) {
            AssetOfferSheet().environment(model).environment(friends).environment(assets)
        }
        // Scannen, out of the tab bar: closed by ✕ or once a code is taken
        .sheet(isPresented: Binding(get: { model.scanning }, set: { model.scanning = $0 })) {
            ScanView()
                .background(FairBackground())
                .overlay(alignment: .topTrailing) { CloseButton(id: "closeScan") { model.scanning = false }.padding(Theme.Space.m) }
                .overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
                .environment(model).environment(friends).environment(assets)
        }
        // the first-run tour; UI tests start with "-noTour"
        .fullScreenCover(isPresented: Binding(get: { model.showsTour && model.splashDone && !ProcessInfo.processInfo.arguments.contains("-noTour") },
                                              set: { if !$0 { model.settings.tutSeen = true; model.tourAgain = false } })) { TourView() }
    }

    /// A website link or `carnivinion://…` opened from outside, read like the website reads its address at start:
    /// `#y=` joins the friends sync, `#s=` merges results, `#c=` / `#q=` put a kingdom on the table.
    private func openLink(_ text: String) async {
        if ShareCode.value(of: "y", in: text) != nil {
            if await friends.join(text, model: model) { model.tab = .settings }
        } else if let code = ShareCode.value(of: "s", in: text) {
            if model.mergeScores(code) != nil { model.tab = .podium } else { model.toast = t("scanFail") }
        } else if let kingdom = ShareCode(data: model.data).kingdom(from: text) {
            model.play(kingdom)
        } else {
            model.toast = t("scanFail")
        }
    }

    private func syncAudio() {
        let audio = FairAudio.shared
        audio.soundOn = model.settings.sound
        audio.volume = model.settings.volume
        audio.musicOn = model.settings.music
    }
}

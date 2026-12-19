import SwiftUI

/// The sky and the fairground behind every screen (web `body` gradient and `buildScene`): hills, windmill, castle,
/// tents and garlands from `Art.xcassets`, with drifting clouds, birds and turning sails drawn here.
struct FairBackground: View {
    /// How far the page in front is scrolled: the scene rises at a seventh of that, at most 40 points (#20).
    /// Read here, not in the root, so scrolling redraws only the background.
    var scroll: ScrollDepth?
    private var depth: CGFloat { scroll?.value ?? 0 }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// In Low Power Mode the sky stands still.
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.scenePhase) private var phase
    /// A few points of depth when the phone is tilted (#20), only while the app is in front; off for a second scene
    /// in a sheet, which the one behind already moves.
    var tilts = true
    private var tilt: CGSize { tilts ? FairTilt.shared.shift : .zero }

    private var rise: CGFloat { reduceMotion || lowPower ? 0 : min(40, max(0, depth / 7)) }

    var body: some View {
        ZStack {
            LinearGradient(stops: [.init(color: Theme.sky1, location: 0), .init(color: Theme.sky2, location: 0.75)],
                           startPoint: .top, endPoint: .bottom)
            GeometryReader { geo in
                // preserveAspectRatio="xMidYMax slice" of the web's 1440 × 1000 scene, a little wider for the tilt
                let scale = max((geo.size.width + 12) / 1440, geo.size.height / 1000)
                TimelineView(.animation(minimumInterval: 1 / 15, paused: reduceMotion || lowPower)) { timeline in
                    let time = reduceMotion ? 40 : timeline.date.timeIntervalSinceReferenceDate
                    ZStack(alignment: .topLeading) {
                        clouds(time)
                        Image("scene").resizable().frame(width: 1440, height: 1000).accessibilityHidden(true)
                        Image("sails").resizable().frame(width: 80, height: 80).accessibilityHidden(true)
                            .rotationEffect(.degrees(time.truncatingRemainder(dividingBy: 16) / 16 * 360))
                            .position(x: 577, y: 758)
                    }
                    .frame(width: 1440, height: 1000, alignment: .topLeading)
                    .scaleEffect(scale, anchor: .topLeading)
                    .offset(x: (geo.size.width - 1440 * scale) / 2 + tilt.width,
                            y: geo.size.height - 1000 * scale - rise + tilt.height)
                }
            }
            if scheme == .dark { Color(hex: 0x0C0E28).opacity(0.46) }
        }
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.12), value: rise)
        .accessibilityHidden(true)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: DispatchQueue.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onChange(of: tilts && !reduceMotion && !lowPower && phase == .active, initial: true) { _, moving in
            if tilts { FairTilt.shared.run(moving) }
        }
        .onDisappear { if tilts { FairTilt.shared.run(false) } }
    }

    /// Web clouds: y, size, seconds per crossing, start offset; they drift from x −260 to 1700.
    private func clouds(_ time: Double) -> some View {
        let clouds: [[Double]] = [[200, 1, 70, -10], [330, 1.3, 95, -50], [470, 0.9, 80, -30], [260, 0.7, 120, -95], [560, 1.1, 105, -70]]
        return ZStack(alignment: .topLeading) {
            ForEach(0..<clouds.count, id: \.self) { index in
                let cloud = clouds[index]
                let (y, k, duration, delay) = (cloud[0], cloud[1], cloud[2], cloud[3])
                let x = -260 + 1960 * ((time - delay).truncatingRemainder(dividingBy: duration) / duration)
                ZStack {
                    Ellipse().frame(width: 120 * k, height: 32 * k)
                    Ellipse().frame(width: 68 * k, height: 32 * k).offset(x: 30 * k, y: -10 * k)
                    Ellipse().frame(width: 52 * k, height: 24 * k).offset(x: -28 * k, y: -6 * k)
                }
                .foregroundStyle(.white.opacity(0.55))
                .position(x: x, y: y)
            }
        }
        .frame(width: 1440, height: 1000, alignment: .topLeading)
    }
}

/// Web birds: three flying across with flapping wings, in the sky strip of the header (the garland's rope), where no text is:
/// the page below never has one crossing a heading. Still in reduced motion and Low Power Mode.
struct HeaderBirds: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        if !reduceMotion && !lowPower {
            TimelineView(.animation(minimumInterval: 1 / 15)) { timeline in
                Canvas { context, size in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    let flap = 1 - 1.6 * abs((time / 0.35).truncatingRemainder(dividingBy: 2) - 1)
                    for (y, duration, delay) in [(4.0, 34.0, -4.0), (12.0, 44.0, -26.0), (8.0, 52.0, -40.0)] {
                        let x = -40 + (size.width + 80) * ((time - delay).truncatingRemainder(dividingBy: duration) / duration)
                        var wings = Path()
                        wings.move(to: CGPoint(x: x, y: y))
                        wings.addQuadCurve(to: CGPoint(x: x + 12, y: y), control: CGPoint(x: x + 6, y: y - 6 * flap))
                        wings.addQuadCurve(to: CGPoint(x: x + 24, y: y), control: CGPoint(x: x + 18, y: y - 6 * flap))
                        context.stroke(wings, with: .color(Theme.woodDark), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    }
                }
            }
            .frame(height: 24)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: DispatchQueue.main)) { _ in
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        }
    }
}

/// The sticky top of every screen (web `header.top`): crown, name and the lute, then the scalloped valance and the garland
/// hanging right under it, all on the sky, so the page scrolls away under them instead of through the pennants.
struct FairHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(DrawFlow.self) private var flow
    @Environment(\.verticalSizeClass) private var sizeClass
    @Environment(\.lowScreen) private var low
    /// "Carnivinion" was held for the version: its release is no tap.
    @State private var nameHeld = false

    /// A phone turned sideways (#22) or any window under about 600 points high: one low row.
    private var compact: Bool { sizeClass == .compact || low }

    var body: some View {
        VStack(spacing: 0) {
            row
            ZStack(alignment: .top) {
                // the sky ends just under the rope and fades out there, so the pennants hang over the page scrolling
                // under them instead of a straight edge cutting off their tips (owner 2026-12-19)
                VStack(spacing: 0) {
                    Theme.sky1.frame(height: Self.rope + 4)
                    LinearGradient(colors: [Theme.sky1, Theme.sky1.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 10)
                }
                Garland().frame(height: 26).padding(.top, Self.rope)
                Valance().frame(height: 13)
                HeaderBirds().frame(maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: Self.trim, alignment: .top)
            .ignoresSafeArea(edges: .horizontal)
            .allowsHitTesting(false)
        }
        // the awning and garland run under a side status bar too (iPhone Duo open, iPad), not only to the safe area
        .background(alignment: .top) {
            Theme.sky1.padding(.bottom, Self.trim).ignoresSafeArea(edges: [.top, .horizontal])
        }
        .zIndex(1)
    }

    /// The scores as link and as the website's file, in the iPhone's share menu; its "QR-Code zeigen" opens the sheet.
    private func shareScores() {
        let codes = ShareCode(data: model.data)
        guard let shared = ScoreShare.code(model.history, codes: codes), let link = URL(string: websiteURL + "#s=" + shared.code)
        else { return }
        var items: [Any] = [link]
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(ScoreShare.fileName())
        if (try? ScoreShare.file(model.history, codes: codes)?.write(to: file, options: .atomic)) != nil { items.append(file) }
        FairShare.present(items) { model.sharingScores = true }
    }

    /// The rope starts where the scallops end (12.5 points under the band), the pennants hang 24 below it.
    static let rope: CGFloat = 10
    static let trim: CGFloat = rope + 26

    private var row: some View {
        HStack(spacing: compact ? 14 : 10) {
            // to the Kingdom tab; it no longer starts a new round, a tap by mistake lost the table (#35, U20): that is Go's job
            Button {
                if nameHeld { nameHeld = false; return }   // the release of a hold only showed the version
                model.tab = .kingdom
            } label: {
                HStack(spacing: 10) {
                    Image("Logo").resizable().interpolation(.high).frame(width: compact ? 28 : 34, height: compact ? 28 : 34).accessibilityHidden(true)
                    Text("Carnivinion")
                        .font(.fair(compact ? 22 : 27, relativeTo: .title2))
                        .foregroundStyle(Theme.redText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .buttonStyle(PressStyle())
            // held: the app's version, e.g. to say which one a bug was seen in (owner 2026-12-19)
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in
                nameHeld = true
                let info = Bundle.main.infoDictionary
                let version = info?["CFBundleShortVersionString"] as? String ?? "?"
                let build = info?["CFBundleVersion"] as? String ?? "?"
                model.toast = t("appVersion", ["v": version, "b": build])
            })
            .accessibilityLabel("Carnivinion")
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint(t("appVersionHint"))
            Spacer()
            // the order of the cards on the table, one tap to the next (owner 2026-12-19: Go already re-deals, so the
            // reload button made way for this)
            if model.currentGame != nil, model.tab == .kingdom, flow.stage == .kingdom, !flow.picking, !flow.busy {
                SortButton { stall($0) }
            }
            // on the expansion grid the wheel of fortune is one tap away, instead of under "Mehr"
            if model.tab == .kingdom, flow.onGrid, !flow.busy {
                Button { flow.toWheel() } label: { stall(WheelIcon().frame(width: 26, height: 26).padding(.top, 3)) }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(t("toWheel"))
                    .accessibilityIdentifier("headerWheel")
            }
            // "Selbst wählen" left the header: it is in "Mehr" already (owner 2026-12-19)
            // on the Podium: share the scores and the games played, in reach at the top (owner 2026-12-19)
            if model.tab == .podium {
                if model.history.contains(where: { $0.result != nil }) {
                    Button { shareScores() } label: {
                        stall(Image(systemName: "square.and.arrow.up").font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(Theme.redText).padding(.top, 1))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(t("shareScores"))
                    .accessibilityIdentifier("headerShareScores")
                }
                Button { model.showHistory() } label: {
                    stall(Image(systemName: "clock.arrow.circlepath").font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Theme.redText).padding(.top, 3))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(t("history"))
                .accessibilityIdentifier("toHistory")
            }
            // the language in one tap beside the music, used often at a table of mixed players (web `langsel`)
            LanguageMenu { stall(Text(Lang.code.uppercased() + " ▾").font(.text(15).weight(.heavy)).foregroundStyle(Theme.text)) }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("headerLanguage")
            // the fair music on or off in one tap; its volume is in Optionen
            Button { model.settings.music.toggle() } label: {
                stall(Image("lute").resizable().frame(width: 24, height: 24)
                    // off: grey and a little lighter, still as dark as the muted ink (≥ 4.5 : 1), not a pale ghost
                    .grayscale(model.settings.music ? 0 : 1)
                    .opacity(model.settings.music ? 1 : 0.7))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(t("music"))
            .accessibilityValue(model.settings.music ? t("on") : t("off"))
            .accessibilityIdentifier("music")
        }
        .padding(.horizontal, 16)
        .padding(.top, compact ? 4 : 12)
        .padding(.bottom, compact ? 2 : 8)
    }

    /// A small striped stall, 40 points tall, in a 44-point target.
    private func stall(_ face: some View) -> some View {
        face
            .padding(.horizontal, 8)
            .frame(minWidth: 40, minHeight: 40)
            .background(Theme.surface)
            .overlay(alignment: .top) { Stripes(colours: [Theme.red, Theme.cream], width: 8).frame(height: 5) }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 10, bottomTrailingRadius: 10,
                                              topTrailingRadius: 4))
            .overlay(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 10, bottomTrailingRadius: 10,
                                            topTrailingRadius: 4).strokeBorder(Theme.wood, lineWidth: 1.5))
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// German or English, switched in the app (web `langsel`; the app has these two of the web's seven).
struct LanguageMenu<Chip: View>: View {
    @Environment(AppModel.self) private var model
    @ViewBuilder let label: Chip
    @State private var open = false

    var body: some View {
        Button { open = true } label: { label }
            .accessibilityLabel(t("language"))
            .accessibilityValue(Lang.code == "en" ? "English" : "Deutsch")
            .fairMenu($open, title: t("language")) {
                [("de", "Deutsch"), ("en", "English")].map { code, name in
                    FairChoice(id: "lang-" + code, title: name, current: Lang.code == code) {
                        FairAudio.shared.play(.wood(on: true))
                        model.setLanguage(code)
                    }
                }
            }
    }
}

/// Red and gold scallops under the header (web `.hval`).
struct Valance: View {
    var body: some View {
        Canvas { context, size in
            for (colour, start) in [(Theme.gold, 28.0), (Theme.red, 14.0)] {
                var x = start
                while x < size.width + 14 {
                    context.fill(Path(ellipseIn: CGRect(x: x - 12.5, y: -12.5, width: 25, height: 25)), with: .color(colour))
                    x += 28
                }
            }
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 3)), with: .color(Theme.red))
        }
        .shadow(color: .black.opacity(0.3), radius: 2, y: 2)
        .accessibilityHidden(true)
    }
}

/// The garland hanging under the header (web `header.top::after`): a rope and four pennants every 120 points.
struct Garland: View {
    var body: some View {
        Canvas { context, size in
            let flags: [(Color, [CGPoint])] = [
                (Theme.red, [CGPoint(x: 4, y: 3.3), CGPoint(x: 14, y: 22), CGPoint(x: 24, y: 4.9)]),
                (Theme.gold, [CGPoint(x: 34, y: 5.8), CGPoint(x: 44, y: 24), CGPoint(x: 54, y: 6.6)]),
                (Theme.blue, [CGPoint(x: 64, y: 6.6), CGPoint(x: 74, y: 24), CGPoint(x: 84, y: 5.8)]),
                (Theme.green, [CGPoint(x: 94, y: 4.9), CGPoint(x: 104, y: 22), CGPoint(x: 114, y: 3.3)])
            ]
            var left = 0.0
            while left < size.width {
                var rope = Path()
                rope.move(to: CGPoint(x: left, y: 2))
                rope.addQuadCurve(to: CGPoint(x: left + 120, y: 2), control: CGPoint(x: left + 60, y: 10))
                context.stroke(rope, with: .color(Theme.woodDark), lineWidth: 1.4)
                for (colour, points) in flags {
                    var flag = Path()
                    flag.addLines(points.map { CGPoint(x: $0.x + left, y: $0.y) })
                    flag.closeSubpath()
                    context.fill(flag, with: .color(colour))
                }
                left += 120
            }
        }
        .accessibilityHidden(true)
    }
}

/// The bottom bar (web `nav.tabs`): cream with a wooden edge, the web's icons, a raven on the open tab,
/// and the round red "Go" that deals a new kingdom from wherever you are.
struct FairTabBar: View {
    @Environment(AppModel.self) private var model
    @Environment(DrawFlow.self) private var flow
    /// The Go was held for the boxes; its release then deals nothing.
    @State private var goHeld: Date?
    /// The last taps on Go: three within eight seconds and the hint says that holding it changes the expansions.
    @State private var goTaps: [Date] = []
    @State private var hinted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A phone turned sideways (#22): the label beside the icon, a lower bar.
    @Environment(\.verticalSizeClass) private var sizeClass

    var body: some View {
        HStack(spacing: 0) {
            // five equal slots: the Go stands exactly in the middle, "Mehr" where History was
            tab(.kingdom, icon: "kingdom", label: "navKingdom")
            tab(.podium, icon: "saved", label: "navPodium")
            goButton
            moreTab
            tab(.settings, icon: "settings", label: "tSettings")
        }
        .frame(maxWidth: .infinity)
        // the bar runs under a side status bar too (iPhone Duo open), like the awning at the top
        .background(alignment: .top) {
            Theme.surface.overlay(alignment: .top) { Theme.wood.frame(height: 3) }.ignoresSafeArea(edges: [.bottom, .horizontal])
        }
        .shadow(color: Color(hex: 0x23214A).opacity(0.08), radius: 9, y: -6)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.4), value: model.tab)
    }

    /// "Mehr": what is needed less often (scanner, wheel, boxes, share, history) in the Kingdom's choice sheet.
    private var moreTab: some View {
        Button {
            FairAudio.shared.play(.tap)
            model.tab = .kingdom
            model.moreRequested = true
        } label: {
            let layout = sizeClass == .compact ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 2))
            layout {
                Image(systemName: "ellipsis.circle").font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(Theme.muted).frame(width: 26, height: 26).accessibilityHidden(true)
                Text(t("more"))
                    .font(.text(12.5, relativeTo: .caption).weight(.bold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: 180)
            .padding(.top, sizeClass == .compact ? 5 : 8)
            .padding(.bottom, sizeClass == .compact ? 3 : 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab-more")
    }

    private func tab(_ tab: AppTab, icon: String, label: String) -> some View {
        let current = model.tab == tab
        return Button { FairAudio.shared.play(.tap); model.tab = tab } label: {
            let layout = sizeClass == .compact ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 2))
            layout {
                Image(current ? "tab-\(icon)" : "tab-\(icon)-off").resizable().frame(width: 26, height: 26).accessibilityHidden(true)
                    .overlay(alignment: .top) {
                        if current {
                            Image("raven").resizable().frame(width: 28, height: 25).accessibilityHidden(true).offset(y: -20)
                                .allowsHitTesting(false)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                Text(t(label))
                    .font(.text(12.5, relativeTo: .caption).weight(current ? .heavy : .bold))
                    .foregroundStyle(current ? Theme.text : Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: 180)
            .padding(.top, sizeClass == .compact ? 5 : 8)
            .padding(.bottom, sizeClass == .compact ? 3 : 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(current ? .isSelected : [])
        .accessibilityIdentifier("tab-\(icon)")
    }

    /// A red medallion with a gold rim, standing higher than the bar.
    private var goButton: some View {
        let size: CGFloat = sizeClass == .compact ? 46 : 64
        return Button {
            // a long press already went to the boxes: its release is no tap
            if let held = goHeld { goHeld = nil; if Date().timeIntervalSince(held) < 5 { return } }
            FairAudio.shared.play(.tap)
            let now = Date()
            // only presses that re-deal the table count: spin, toss and the step after are no re-dealing
            if flow.stage == .kingdom, !flow.picking { goTaps = goTaps.filter { now.timeIntervalSince($0) < 8 } + [now] }
            if goTaps.count >= 3, !hinted {   // re-dealing again and again: the other boxes are one long press away (owner 2026-12-19)
                goTaps = []
                hinted = true   // once per start is enough
                // after the deal, whose own note would replace it
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.5))
                    if model.toast == nil { model.toast = t("goHoldHint") }   // a deal's own warning comes first
                }
            }
            model.tab = .kingdom
            model.goDeal = true
        } label: {
            Text(t("go"))
                .font(.fair(size * 0.36, relativeTo: .headline))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(6)
                .frame(width: size, height: size)
                .background(Circle().fill(Theme.red))
                .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 3))
                .shadow(color: Theme.shade.opacity(0.45), radius: 4, y: 4)
        }
        .buttonStyle(PressStyle())
        // nothing ticked on the grid: nothing to deal (it would not guess the boxes)
        .disabled(model.tab == .kingdom && !flow.canDeal)
        .grayscale(model.tab == .kingdom && !flow.canDeal ? 1 : 0)
        .opacity(model.tab == .kingdom && !flow.canDeal ? 0.6 : 1)
        // held: back to the expansions to tap, the way "Mehr › Erweiterungen" goes
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
            goHeld = Date()
            toBoxes()
        })
        .sensoryFeedback(.impact, trigger: goHeld) { _, held in held != nil }
        .accessibilityAction(named: t("st2")) { toBoxes() }
        .frame(maxWidth: 180)
        .offset(y: sizeClass == .compact ? -8 : -18)
        .accessibilityIdentifier("tab-go")
    }

    private func toBoxes() {
        guard !flow.busy else { return }
        FairAudio.shared.play(.tap)
        model.tab = .kingdom
        flow.startManual()
    }
}

/// A big centred title with a halo and its lead line (web `h2.big`, `p.lead`).
struct StageTitle: View {
    /// The room above the title: the normal gap under the header's garland.
    static let top: CGFloat = Theme.Space.garland

    let title: String
    var lead = ""

    var body: some View {
        VStack(spacing: Theme.Space.xs) {
            Text(title)
                .font(.fair(30))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.text)
                .halo()
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("pageTitle")
            if !lead.isEmpty {
                Text(lead)
                    .font(.text(16).weight(.semibold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.muted)
                    .halo()
            }
        }
        .padding(.horizontal, Theme.Space.l)
        .padding(.top, Self.top)
    }
}

/// A market-tent button of the action bar (web `.actionbar .btn`): striped roof, scallops, wooden edge.
struct TentButton: View {
    let title: String
    var primary = false
    /// For UI tests; the primary button is always "primaryAction".
    var id = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) { TentFace(title: title, primary: primary) }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier(primary ? "primaryAction" : id)
    }
}

/// The look of a tent button, also the label of the action bar's "More" menu.
struct TentFace: View {
    let title: String
    var primary = false
    /// A phone turned sideways (#22): a lower roof.
    @Environment(\.verticalSizeClass) private var sizeClass
    private var roof: CGFloat { sizeClass == .compact ? (primary ? 28 : 22) : (primary ? 44 : 34) }

    var body: some View {
        Text(title)
            .font(.text(primary ? 17.5 : 16, relativeTo: .headline).weight(.heavy))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(primary ? Color.white : Theme.ink)
            .padding(.horizontal, primary ? 16 : 12)
            .padding(.top, primary ? 12 : 10)
            .padding(.bottom, primary ? 10 : 9)
            .background(TentBody(primary: primary))
            .overlay(alignment: .top) {
                TentRoof(primary: primary)
                    .frame(height: roof)
                    .padding(.horizontal, primary ? -11 : -9)
                    .alignmentGuide(.top) { $0[.bottom] - 1 }
            }
            .overlay(alignment: .top) { Scallops(colour: primary ? Theme.gold : Theme.blue).padding(.horizontal, primary ? -11 : -9) }
            .compositingGroup()
            .shadow(color: Theme.shade.opacity(0.5), radius: 4, y: 6)
            .padding(.top, roof)
    }

    private struct TentBody: View {
        let primary: Bool
        var body: some View {
            let shape = UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 10, bottomTrailingRadius: 10, topTrailingRadius: 3)
            ZStack {
                shape.fill(Theme.redDark).offset(y: primary ? 5 : 0).opacity(primary ? 1 : 0)
                shape.fill(primary ? Theme.red : Theme.paper)
                shape.strokeBorder(primary ? Theme.redDark : Theme.wood, lineWidth: 2)
            }
        }
    }
}

/// Striped triangle roof of a tent button.
struct TentRoof: View {
    let primary: Bool

    var body: some View {
        Canvas { context, size in
            let roof = Path { path in
                path.move(to: CGPoint(x: size.width / 2, y: 0))
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.addLine(to: CGPoint(x: 0, y: size.height))
                path.closeSubpath()
            }
            context.clip(to: roof)
            var x = 0.0
            var index = 0
            while x < size.width {
                let colour = index.isMultiple(of: 2) ? (primary ? Theme.red : Theme.blue) : (primary ? Theme.gold : Theme.cream)
                context.fill(Path(CGRect(x: x, y: 0, width: 13, height: size.height)), with: .color(colour))
                x += 13
                index += 1
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(stops: [.init(color: .black.opacity(0.18), location: 0), .init(color: .clear, location: 0.3),
                                 .init(color: .clear, location: 0.6), .init(color: .black.opacity(0.22), location: 1)]),
                startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)))
        }
        .accessibilityHidden(true)
    }
}

/// A row of half circles hanging from a roof edge.
struct Scallops: View {
    let colour: Color
    var step = 13.0

    var body: some View {
        Canvas { context, size in
            var x = step / 2
            while x < size.width {
                // half circles hanging under the roof's edge, not hidden in its stripes
                context.fill(Path(ellipseIn: CGRect(x: x - step / 2, y: -step / 2, width: step, height: step)), with: .color(colour))
                x += step
            }
        }
        .frame(height: step / 2)
        .accessibilityHidden(true)
    }
}

/// Buttons sink a little when pressed, like the web's `:active`.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 3 : 0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

extension View {
    /// The soft light glow behind text on the sky (web `text-shadow: var(--halo)`).
    func halo() -> some View {
        shadow(color: Theme.halo, radius: 3).shadow(color: Theme.halo, radius: 7)
    }

    /// A light wooden chip (web `.chip`, `.langsel`).
    func woodChip(on: Bool = false) -> some View {
        font(.text(14.5, relativeTo: .subheadline).weight(.heavy))
            .foregroundStyle(on ? Color.white : Theme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(LinearGradient(
                colors: on ? [Color(hex: 0xB8423A), Color(hex: 0x8E2723)] : [Color(hex: 0xE6BD86), Color(hex: 0xBE8A55)],
                startPoint: .top, endPoint: .bottom)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.35), lineWidth: 1).blendMode(.overlay))
            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 2)
    }
}

/// A dark wooden track with a light wooden slider on the chosen option (web `.seg`).
struct WoodSegment<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(Value, String)]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let (value, label) = options[index]
                let on = value == selection
                Button { if !on { FairAudio.shared.play(.wood(on: true)) }; selection = value } label: {
                    Text(label)
                        .font(.text(14.5, relativeTo: .subheadline).weight(.heavy))
                        .foregroundStyle(on ? Theme.ink : Color(hex: 0xE9D6B4))
                        .lineLimit(1)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(LinearGradient(colors: [Color(hex: 0xE6BD86), Color(hex: 0xBE8A55)], startPoint: .top,
                                        endPoint: .bottom))
                                    .shadow(color: .black.opacity(0.45), radius: 1, y: 2)
                            }
                        }
                        .contentShape(HitArea(dy: 10))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 9).fill(LinearGradient(colors: [Theme.woodDark, Theme.woodMid], startPoint: .top,
            endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.black.opacity(0.35), lineWidth: 1))
        .animation(.spring(duration: 0.2), value: selection)
    }
}

/// How far the page in front is scrolled, kept apart from the root view so a scroll frame does not redraw every tab.
@Observable final class ScrollDepth {
    var value: CGFloat = 0
}

/// The window is low (under about 600 points, or across: the iPhone Duo closed, an iPad in landscape): chrome shrinks.
private struct LowScreenKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var lowScreen: Bool {
        get { self[LowScreenKey.self] }
        set { self[LowScreenKey.self] = newValue }
    }
}

/// How far the page in front is scrolled, for the background's depth (#20).
private struct ScrollDepthKey: EnvironmentKey {
    static let defaultValue: (CGFloat) -> Void = { _ in }
}

extension EnvironmentValues {
    var scrollDepth: (CGFloat) -> Void {
        get { self[ScrollDepthKey.self] }
        set { self[ScrollDepthKey.self] = newValue }
    }
}

private struct FairParallax: ViewModifier {
    @Environment(\.scrollDepth) private var report

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content
                // only the first 280 points move the scene (its rise stops at 40): further down nothing is reported
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    min(280, max(0, geometry.contentOffset.y + geometry.contentInsets.top).rounded())
                } action: { _, depth in
                    report(depth)
                }
                .onDisappear { report(0) }
        } else {
            content
        }
    }
}

extension View {
    /// The fairground behind moves a little with this scroll view (iOS 18 and later).
    func fairParallax() -> some View { modifier(FairParallax()) }
}

/// A small wheel of fortune for the header: red and cream wedges in a gold rim.
struct WheelIcon: View {
    var body: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2), radius = min(size.width, size.height) / 2 - 1.5
            for wedge in 0..<8 {
                var path = Path()
                path.move(to: centre)
                path.addArc(center: centre, radius: radius, startAngle: .degrees(Double(wedge) * 45 - 90),
                            endAngle: .degrees(Double(wedge + 1) * 45 - 90), clockwise: false)
                path.closeSubpath()
                context.fill(path, with: .color(wedge.isMultiple(of: 2) ? Theme.red : Theme.cream))
            }
            let rim = Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
            context.stroke(rim, with: .color(Theme.gold), lineWidth: 2.5)
            context.fill(Path(ellipseIn: CGRect(x: centre.x - 3, y: centre.y - 3, width: 6, height: 6)), with: .color(Theme.gold))
        }
        .accessibilityHidden(true)
    }
}

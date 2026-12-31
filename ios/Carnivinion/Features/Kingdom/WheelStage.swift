import SwiftUI

/// Step 1: how many boxes – the wheel of fortune, or a number picked by hand (web `renderWheel`).
struct WheelStage: View {
    @Environment(AppModel.self) private var model
    @Bindable var flow: DrawFlow
    /// The room above the action bar: the wheel shrinks so it is seen whole without scrolling.
    var height: CGFloat = .infinity
    var width: CGFloat = 0
    @Environment(\.verticalSizeClass) private var sizeClass

    /// A wide, low screen (iPad across, the open iPhone Duo, a phone sideways): question on the left, wheel on the right,
    /// both seen whole.
    private var wide: Bool { sizeClass == .compact || width > 700 && height < 800 }
    /// A short screen (the closed iPhone Duo): the title without its lead, and a smaller wheel that stays in sight.
    private var short: Bool { !wide && height < 450 }

    var body: some View {
        if wide {
            // from the top: the wheel's stand reaches below the action bar, and the question with its switch stays above it
            HStack(alignment: .top, spacing: 28) {
                VStack(spacing: 8) { question; line }.frame(maxWidth: 420)
                wheelOrDrum(room: sizeClass == .compact ? height - 16 : height - 220).padding(.top, Theme.Space.m)
            }
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 8) {
                question
                line
                // the face must be seen whole; its stand and the counter may stand behind the buttons
                // the same room before, during and after a spin, so the wheel keeps its size and place (#161)
                wheelOrDrum(room: height - (short ? 316 : 326))
            }
            .frame(maxWidth: .infinity)   // centred on an iPad, where the booth stops at its own width
        }
    }

    @ViewBuilder private var question: some View {
        // on a phone, upright or sideways, the "Spin!" button says what the lead says, and the wheel and the switch get the line
        StageTitle(title: t("q1"), lead: wide && sizeClass != .compact ? t("q1l") : "")
        ModeMenu()
    }

    /// One line over the wheel that never changes its height: the switch, empty while the wheel spins, then the spun count.
    private var line: some View {
        let spun = flow.count != nil && !flow.pickCount
        return ZStack {
            // the number picked by hand instead of the wheel, next to it as on the web (`.picktog`)
            Toggle(t("pickToggle"), isOn: $flow.pickCount).toggleStyle(WoodToggleStyle())
                .opacity(flow.busy || spun ? 0 : 1)
                .disabled(flow.busy || spun)
                .accessibilityHidden(flow.busy || spun)
            Text("\(flow.count ?? 1) " + t(flow.count ?? 1 == 1 ? "oneBox" : "nBoxes"))
                .font(.fair(32))
                .foregroundStyle(Theme.redText)
                .padding(.horizontal, 22)
                .padding(.vertical, 2)
                .background(Capsule().fill(Theme.surface))
                .shadow(color: Theme.woodDark.opacity(0.12), radius: 6, y: 4)
                .opacity(spun ? 1 : 0)
                .accessibilityHidden(!spun)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    /// The wheel in its booth, as big as the room allows; or the number drum when the count is picked by hand.
    @ViewBuilder private func wheelOrDrum(room fullRoom: CGFloat) -> some View {
        // the round Go stands out of the tab bar into the room above it (the action bar is already left out of `height`)
        let room = fullRoom - 24
        if flow.pickCount && !flow.busy {
            drum
        } else if sizeClass == .compact || short {
            wheel(room: room)   // a phone sideways or a short screen: no booth, so the whole face fits the height
        } else {
            // upright, the "Spin!" tent stands in front of the counter: no sign there, it would be half hidden (owner 2026-12-19)
            Booth(sign: wide ? t("wheelSign") : nil) { wheel(room: room) }.frame(maxWidth: 460)
        }
    }

    private func wheel(room: CGFloat) -> some View {
        ZStack {
            WheelView(segments: flow.segments, rotation: flow.rotation, spin: { Task { await flow.spin() } }, busy: flow.busy)
                .frame(maxWidth: min(340, max(130, room)))   // the closed iPhone Duo is short: a smaller wheel, still whole
                .padding(.horizontal, 30)
                .padding(.bottom, -6)
            Confetti(trigger: flow.celebration)
        }
    }

    /// The number drum: dark wood, gold numbers (web `.drumwrap`).
    private var drum: some View {
        Picker(t("pickToggle"), selection: $flow.pickedCount) {
            ForEach(1...max(1, model.playableBoxes.count), id: \.self) { count in
                Text("\(count) ").font(.fair(34)) + Text(t(count == 1 ? "oneBox" : "nBoxes")).font(.text(15).weight(.bold))
            }
        }
        .pickerStyle(.wheel)
        .foregroundStyle(Theme.paleGold)
        .environment(\.colorScheme, .dark)
        .frame(width: 280, height: sizeClass == .compact ? 180 : 260)
        .background(LinearGradient(stops: [.init(color: Theme.ink, location: 0), .init(color: Theme.woodDark, location: 0.18),
                                           .init(color: Theme.woodMid, location: 0.5), .init(color: Theme.woodDark, location: 0.82),
                                           .init(color: Theme.ink, location: 1)], startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.wood, lineWidth: 4))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.gold, lineWidth: 2).padding(-3))
        .shadow(color: .black.opacity(0.4), radius: 14, y: 14)
        .padding(.vertical, 14)
    }
}

/// The wheel of the web's `wheelSVG` (viewBox −165 −165 330 410): stand, studded rim and the turning face,
/// with the red pointer on top and the wooden hub button.
struct WheelView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let segments: [Int]
    let rotation: Double
    let spin: () -> Void
    let busy: Bool

    private static let colours: [Int] = [0xA8322D, 0xF1E6C8, 0x2F4F8F, 0xD6A032, 0x3F6B3A, 0xF1E6C8, 0x6E3B63, 0xD6A032]

    var body: some View {
        GeometryReader { geo in
            let k = geo.size.width / 330
            ZStack(alignment: .topLeading) {
                frame.frame(width: geo.size.width, height: geo.size.height)
                    // on the stand, which does not turn: around the whole wheel it was worked out again every frame of a spin
                    .shadow(color: Theme.woodDark.opacity(0.35), radius: 7, y: 10)
                face
                    .frame(width: 280 * k, height: 280 * k)
                    .rotationEffect(.degrees(rotation))
                    .position(x: 165 * k, y: 165 * k)
                pointer.position(x: geo.size.width / 2, y: 18)
                Button(action: spin) {
                    Text(t("spin").replacingOccurrences(of: "!", with: ""))
                        .font(.fair(21, relativeTo: .headline))
                        .foregroundStyle(Theme.paper)
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.3 : 0.5)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // the hub has one size
                        .lineLimit(1)
                        .padding(12 * k)   // the word stays off the hub's gold ring
                        .frame(width: 92 * k, height: 92 * k)
                        .background(Circle().fill(Theme.wood))
                        .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 5))
                        .shadow(color: .black.opacity(0.3), radius: 6, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(busy)
                .accessibilityLabel(t("spin"))
                .accessibilityIdentifier("wheelHub")
                .position(x: 165 * k, y: 165 * k)
            }
        }
        .aspectRatio(330 / 410, contentMode: .fit)
    }

    /// Stand, rim, spokes and studs, which do not turn.
    private var frame: some View {
        Canvas { context, size in
            let k = size.width / 330
            context.translateBy(x: 165 * k, y: 165 * k)
            context.scaleBy(x: k, y: k)
            let line = Color(hex: 0x4E3321)
            var legs = Path()
            legs.addLines([CGPoint(x: -18, y: 20), CGPoint(x: -112, y: 238), CGPoint(x: -86, y: 238), CGPoint(x: -4, y: 40)])
            legs.closeSubpath()
            legs.addLines([CGPoint(x: 18, y: 20), CGPoint(x: 112, y: 238), CGPoint(x: 86, y: 238), CGPoint(x: 4, y: 40)])
            legs.closeSubpath()
            context.fill(legs, with: .color(Theme.woodMid))
            context.stroke(legs, with: .color(line), lineWidth: 2)
            context.fill(Path(roundedRect: CGRect(x: -120, y: 232, width: 240, height: 12), cornerRadius: 3),
                with: .color(Color(hex: 0x5A3B27)))
            let rim = Path(ellipseIn: CGRect(x: -162, y: -162, width: 324, height: 324))
            context.fill(rim, with: .color(Theme.wood))
            context.stroke(rim, with: .color(line), lineWidth: 3)
            for index in 0..<16 {
                let angle = (Double(index) * 22.5 - 90) * .pi / 180
                var spoke = Path()
                spoke.move(to: CGPoint(x: cos(angle) * 144, y: sin(angle) * 144))
                spoke.addLine(to: CGPoint(x: cos(angle) * 160, y: sin(angle) * 160))
                context.stroke(spoke, with: .color(line), lineWidth: 1.4)
            }
            context.stroke(Path(ellipseIn: CGRect(x: -144, y: -144, width: 288, height: 288)), with: .color(line), lineWidth: 2)
            for index in 0..<16 {
                let angle = (Double(index) * 22.5 + 11.25 - 90) * .pi / 180
                let stud = Path(ellipseIn: CGRect(x: cos(angle) * 151 - 4.6, y: sin(angle) * 151 - 4.6, width: 9.2, height: 9.2))
                context.fill(stud, with: .color(Color(hex: 0xE2B65A)))
                context.stroke(stud, with: .color(Color(hex: 0x8A6420)), lineWidth: 1)
            }
        }
    }

    /// The coloured segments with their numbers and the gold ring.
    private var face: some View {
        Canvas { context, size in
            let count = segments.count
            guard count > 0 else { return }
            let radius = size.width / 2
            let k = radius / 140
            let centre = CGPoint(x: radius, y: radius)
            let step = 360 / Double(count)
            for (index, value) in segments.enumerated() {
                var hex = Self.colours[index % Self.colours.count]
                if index == count - 1 && hex == Self.colours[0] { hex = Self.colours[2] }
                var slice = Path()
                slice.move(to: centre)
                slice.addArc(center: centre, radius: radius, startAngle: .degrees(Double(index) * step - 90),
                             endAngle: .degrees(Double(index + 1) * step - 90), clockwise: false)
                slice.closeSubpath()
                context.fill(slice, with: .color(Color(hex: hex)))
                context.stroke(slice, with: .color(Theme.woodDark), lineWidth: 2 * k)
                var label = context
                label.translateBy(x: centre.x, y: centre.y)
                label.rotate(by: .degrees((Double(index) + 0.5) * step))
                let light = hex == 0xF1E6C8 || hex == 0xD6A032
                label.draw(Text("\(value)").font(.fair((count > 12 ? 26 : 34) * k)).foregroundColor(light ? Theme.goldInk : .white),
                           at: CGPoint(x: 0, y: -radius * 0.7))
            }
            context.stroke(Path(ellipseIn: CGRect(x: 0, y: 0, width: size.width, height: size.height)), with: .color(Theme.gold),
                lineWidth: 4 * k)
        }
    }

    private var pointer: some View {
        Canvas { context, _ in
            var drop = Path()
            drop.move(to: CGPoint(x: 19, y: 46))
            drop.addLine(to: CGPoint(x: 4, y: 12))
            drop.addArc(center: CGPoint(x: 19, y: 12), radius: 15, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            drop.closeSubpath()
            context.fill(drop, with: .color(Theme.red))
            context.stroke(drop, with: .color(Theme.woodDark), lineWidth: 2.5)
            let dot = Path(ellipseIn: CGRect(x: 14, y: 9, width: 10, height: 10))
            context.fill(dot, with: .color(Theme.gold))
            context.stroke(dot, with: .color(Theme.woodDark), lineWidth: 1.5)
        }
        .frame(width: 38, height: 48)
        .shadow(color: .black.opacity(0.25), radius: 1.5, y: 3)
        .accessibilityHidden(true)
    }
}

/// The game mode sign: shows the mode and changes it in place (web `modeChip`).
struct ModeMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Text(t("modeNowL")).font(.text(12, relativeTo: .caption).weight(.bold)).opacity(0.85)
                WholeWords(t("mode.\(model.settings.mode).n")).font(.card(18.5)).foregroundStyle(.white)
                Text("▾").font(.text(13))
            }
            .foregroundStyle(Theme.paleGold)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.red))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.gold, lineWidth: 2))
            .shadow(color: .black.opacity(0.3), radius: 3, y: 3)
            .rotationEffect(.degrees(-1.5))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("modeMenu")
        // the fair's choice sheet, each mode with its line from the website (web `modeChip` → `openSheet`)
        .fairMenu($open, title: t("modeNowL")) {
            GameMode.ids.map { id in
                FairChoice(id: "mode-" + id, title: t("mode.\(id).n"), detail: t("mode.\(id).d"),
                           current: model.settings.mode == id) { model.settings.mode = id }
            }
        }
        .padding(.vertical, 4)
    }
}

/// A label with the wooden switch next to it, on the sky.
struct WoodToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.label
                .font(.text(16).weight(.heavy))
                .foregroundStyle(Theme.text)
                .halo()
            WoodSwitch(isOn: configuration.$isOn)
        }
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

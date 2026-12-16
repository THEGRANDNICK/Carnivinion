import SwiftUI

/// Step 1: how many boxes – the wheel of fortune, or a number picked by hand (web `renderWheel`).
struct WheelStage: View {
    @Environment(AppModel.self) private var model
    @Bindable var flow: DrawFlow

    var body: some View {
        VStack(spacing: 8) {
            StageTitle(title: t("q1"), lead: t("q1l"))
            ModeMenu()
            if !flow.busy {
                Toggle(t("pickToggle"), isOn: $flow.pickCount)
                    .toggleStyle(WoodToggleStyle())
                    .padding(.top, 6)
            }
            if flow.pickCount && !flow.busy {
                drum
            } else {
                Text(flow.count.map { "\($0) " + t($0 == 1 ? "oneBox" : "nBoxes") } ?? "")
                    .font(.fair(32))
                    .foregroundStyle(Theme.red)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.surface).opacity(flow.count == nil ? 0 : 1))
                    .shadow(color: Theme.woodDark.opacity(0.12), radius: 6, y: 4)
                    .contentTransition(.numericText())
                    .frame(minHeight: 50)
                    .accessibilityAddTraits(.updatesFrequently)
                Booth(sign: t("wheelSign")) {
                    ZStack {
                        WheelView(segments: flow.segments, rotation: flow.rotation, spin: { Task { await flow.spin() } },
                                  busy: flow.busy)
                            .frame(maxWidth: 340)
                            .padding(.horizontal, 30)
                            .padding(.bottom, -6)
                        Confetti(trigger: flow.celebration)
                    }
                }
            }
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
        .frame(width: 280, height: 260)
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
                face
                    .frame(width: 280 * k, height: 280 * k)
                    .rotationEffect(.degrees(rotation))
                    .position(x: 165 * k, y: 165 * k)
                pointer.position(x: geo.size.width / 2, y: 18)
                Button(action: spin) {
                    Text(t("spin").replacingOccurrences(of: "!", with: ""))
                        .font(.fair(21, relativeTo: .headline))
                        .foregroundStyle(Theme.paper)
                        .minimumScaleFactor(0.6)
                        .frame(width: 92 * k, height: 92 * k)
                        .background(Circle().fill(Theme.wood))
                        .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 5))
                        .shadow(color: .black.opacity(0.3), radius: 6, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(busy)
                .accessibilityLabel(t("spin"))
                .position(x: 165 * k, y: 165 * k)
            }
        }
        .aspectRatio(330 / 410, contentMode: .fit)
        .shadow(color: Theme.woodDark.opacity(0.35), radius: 7, y: 10)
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

    var body: some View {
        @Bindable var model = model
        Menu {
            Picker(t("modeNowL"), selection: $model.settings.mode) {
                ForEach(GameMode.ids, id: \.self) { id in Text(t("mode.\(id).n")).tag(id) }
            }
        } label: {
            HStack(spacing: 8) {
                Text(t("modeNowL")).font(.text(12, relativeTo: .caption).weight(.bold)).opacity(0.85)
                Text(t("mode.\(model.settings.mode).n")).font(.card(18.5)).foregroundStyle(.white)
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
        .padding(.vertical, 4)
    }
}

/// The web's wooden switch: a brass-studded slider in a dark groove, green when on.
struct WoodToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                configuration.label
                    .font(.text(16).weight(.heavy))
                    .foregroundStyle(Theme.text)
                    .halo()
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(LinearGradient(colors: configuration.isOn ? [Color(hex: 0x2E5A2A), Theme.green] : [Theme.woodDark,
                            Theme.woodMid],
                                             startPoint: .top, endPoint: .bottom))
                        .shadow(color: .black.opacity(0.6), radius: 2.5, y: 2)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(LinearGradient(colors: [Color(hex: 0xE6BD86), Color(hex: 0xBE8A55)], startPoint: .top, endPoint: .bottom))
                        .overlay(Circle().fill(Color(hex: 0x9A7020)).frame(width: 7))
                        .overlay(Circle().fill(Color(hex: 0xF3D27A)).frame(width: 5))
                        .frame(width: 26, height: 24)
                        .shadow(color: .black.opacity(0.5), radius: 1.5, y: 2)
                        .padding(3)
                }
                .frame(width: 58, height: 30)
                .animation(.spring(duration: 0.18, bounce: 0.4), value: configuration.isOn)
            }
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

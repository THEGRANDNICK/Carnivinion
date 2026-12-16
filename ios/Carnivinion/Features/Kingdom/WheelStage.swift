import SwiftUI

/// Step 1: how many boxes – the wheel of fortune, or a number picked by hand.
struct WheelStage: View {
    @Environment(AppModel.self) private var model
    @Bindable var flow: DrawFlow

    var body: some View {
        VStack(spacing: 12) {
            StageTitle(title: t("q1"), lead: t("q1l"))
            ModeMenu()
            if !flow.busy {
                Toggle(t("pickToggle"), isOn: $flow.pickCount)
                    .font(.text(16).weight(.semibold))
                    .tint(Palette.good)
                    .padding(.horizontal, 24)
            }
            if flow.pickCount && !flow.busy {
                Picker(t("pickToggle"), selection: $flow.pickedCount) {
                    ForEach(1...max(1, model.playableBoxes.count), id: \.self) { count in
                        Text("\(count) " + t(count == 1 ? "oneBox" : "nBoxes")).tag(count)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 150)
            } else {
                Text(flow.count.map { "\($0) " + t($0 == 1 ? "oneBox" : "nBoxes") } ?? " ")
                    .font(.fair(34))
                    .foregroundStyle(Theme.red)
                    .contentTransition(.numericText())
                    .accessibilityAddTraits(.updatesFrequently)
                Booth(sign: t("wheelSign")) {
                    ZStack {
                        WheelView(segments: flow.segments, rotation: flow.rotation)
                            .frame(maxWidth: 320)
                        Button { Task { await flow.spin() } } label: {
                            Text(t("spin").replacingOccurrences(of: "!", with: ""))
                                .font(.fair(22, relativeTo: .headline))
                                .foregroundStyle(Theme.cream)
                                .frame(width: 84, height: 84)
                                .background(Circle().fill(Theme.wood))
                                .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 4))
                        }
                        .buttonStyle(.plain)
                        .disabled(flow.busy)
                        .accessibilityLabel(t("spin"))
                        Confetti(trigger: flow.celebration)
                    }
                }
            }
        }
    }
}

/// The wheel itself, drawn like the web's `wheelSVG`: coloured segments with numbers, a studded wooden rim and the pointer.
struct WheelView: View {
    let segments: [Int]
    let rotation: Double

    private static let colours: [Color] = [Theme.red, Theme.cream, Theme.blue, Theme.gold, Theme.green, Theme.cream, Theme.plum, Theme.gold]

    var body: some View {
        ZStack(alignment: .top) {
            rim
            face
                .padding(22)
                .rotationEffect(.degrees(rotation))
            pointer
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private var rim: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            context.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: size.width, height: size.height)), with: .color(Theme.wood))
            context.stroke(Path(ellipseIn: CGRect(x: 1.5, y: 1.5, width: size.width - 3, height: size.height - 3)),
                           with: .color(Theme.woodDark), lineWidth: 3)
            for index in 0..<16 {
                let angle = (Double(index) * 22.5 + 11.25 - 90) * .pi / 180
                let point = CGPoint(x: centre.x + cos(angle) * radius * 0.93, y: centre.y + sin(angle) * radius * 0.93)
                context.fill(Path(ellipseIn: CGRect(x: point.x - 4.5, y: point.y - 4.5, width: 9, height: 9)), with: .color(Theme.gold))
            }
        }
    }

    private var face: some View {
        Canvas { context, size in
            let count = segments.count
            guard count > 0 else { return }
            let radius = min(size.width, size.height) / 2
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let step = 360 / Double(count)
            for (index, value) in segments.enumerated() {
                var colour = Self.colours[index % Self.colours.count]
                if index == count - 1 && index % Self.colours.count == 0 { colour = Theme.blue }
                var slice = Path()
                slice.move(to: centre)
                slice.addArc(center: centre, radius: radius, startAngle: .degrees(Double(index) * step - 90),
                             endAngle: .degrees(Double(index + 1) * step - 90), clockwise: false)
                slice.closeSubpath()
                context.fill(slice, with: .color(colour))
                context.stroke(slice, with: .color(Theme.woodDark), lineWidth: 2)
                let middle = (Double(index) + 0.5) * step
                let light = colour == Theme.cream || colour == Theme.gold
                var label = context
                label.translateBy(x: centre.x, y: centre.y)
                label.rotate(by: .degrees(middle))
                label.draw(Text("\(value)").font(.fair(count > 12 ? 22 : 30)).foregroundColor(light ? Theme.ink : .white),
                           at: CGPoint(x: 0, y: -radius * 0.7))
            }
            context.stroke(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(Theme.gold), lineWidth: 4)
        }
    }

    private var pointer: some View {
        Image(systemName: "mappin")
            .font(.system(size: 34, weight: .black))
            .foregroundStyle(Theme.red)
            .shadow(color: .black.opacity(0.4), radius: 1, y: 1)
            .offset(y: -8)
            .accessibilityHidden(true)
    }
}

/// Big title and one lead line of a step.
struct StageTitle: View {
    let title: String
    let lead: String

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.fair(30))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.text)
                .accessibilityAddTraits(.isHeader)
            Text(lead)
                .font(.text(16))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.textSecondary)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }
}

/// The game mode chip: shows the mode and changes it in place (web `modeChip`).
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
                Text(t("modeNowL")).font(.text(13).weight(.semibold))
                Text(t("mode.\(model.settings.mode).n")).font(.fair(20, relativeTo: .headline))
                Image(systemName: "chevron.down").font(.caption.weight(.bold)).accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.red))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.gold, lineWidth: 2))
        }
    }
}

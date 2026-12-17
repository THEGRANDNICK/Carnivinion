import SwiftUI

/// A box's round coat of arms: the player's own picture for the box, else the box icon from the imported pictures,
/// else the emblem exported from the web app (`Emblems.xcassets`), like the web's `emblem()`.
/// Under `.boxSheets()` it is a button that opens the box sheet.
struct Emblem: View {
    let box: String
    var size: CGFloat = 40
    @Environment(Assets.self) private var assets: Assets?
    @Environment(AppModel.self) private var model: AppModel?
    @Environment(\.openBox) private var openBox

    var body: some View {
        if let openBox {
            Button { openBox(box) } label: { picture }
                .buttonStyle(.plain)
                .accessibilityLabel(model?.boxName(box) ?? box)
        } else {
            picture
        }
    }

    private var picture: some View {
        Group {
            if let photo = assets?.image("box:\(box)") {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size * 0.9, height: size * 0.9)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Theme.gold, lineWidth: size / 16))
            } else if let icon = assets?.icon(box: box) {
                // the box icon on a cream disc, as on the website
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.175)
                    .background(Circle().fill(Color(hex: 0xFBF6E9)))
                    .overlay(Circle().strokeBorder(Theme.gold, lineWidth: max(1, size / 20)))
            } else {
                Image("emblem-\(box)").resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A market stall (web `.booth`): striped roof with scallops, two poles with pennants, a striped back wall
/// holding the moment, and a wooden counter with a red sign.
struct Booth<Content: View>: View {
    var sign: String?
    var wide = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
                .padding(.horizontal, 12)
                .padding(.top, 18)
                .frame(maxWidth: .infinity)
                .background(BackWall())
                .padding(.horizontal, 12)
                .zIndex(1)
            if let sign { Counter(sign: sign).padding(.horizontal, -2).zIndex(2) }
        }
        .padding(.top, 58)
        .background(alignment: .top) {
            HStack {
                Pole()
                Spacer()
                Pole()
            }
            .padding(.horizontal, 10)
            .padding(.top, 30)
        }
        .overlay(alignment: .top) { StallRoof() }
        .frame(maxWidth: wide ? 760 : 480)
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.bottom, 40)
    }
}

/// Roof, valance and pennants of a stall or the card table (web `.roof`, `.valance`, `.pflag`).
struct StallRoof: View {
    var body: some View {
        ZStack(alignment: .top) {
            Canvas { context, size in
                let inset = size.width * 0.03
                context.clip(to: Path { path in
                    path.addLines([CGPoint(x: inset, y: 0), CGPoint(x: size.width - inset, y: 0),
                                   CGPoint(x: size.width, y: size.height), CGPoint(x: 0, y: size.height)])
                })
                var x = 0.0
                var index = 0
                while x < size.width {
                    context.fill(Path(CGRect(x: x, y: 0, width: 30, height: size.height)),
                                 with: .color(index.isMultiple(of: 2) ? Theme.red : Theme.cream))
                    x += 30
                    index += 1
                }
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(stops: [.init(color: .black.opacity(0.12), location: 0), .init(color: .clear, location: 0.4),
                                     .init(color: .black.opacity(0.2), location: 1)]),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            }
            .frame(height: 40)
            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 3)
            Canvas { context, size in
                for (colour, start) in [(Theme.cream, 0.0), (Theme.red, 30.0)] {
                    var x = start
                    while x < size.width + 15 {
                        context.fill(Path(ellipseIn: CGRect(x: x - 14.5, y: -14.5, width: 29, height: 29)), with: .color(colour))
                        x += 60
                    }
                }
            }
            .frame(height: 16)
            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 4)
            .padding(.top, 39)
            HStack {
                Pennant(colour: Theme.gold)
                Spacer()
                Pennant(colour: Theme.blue)
            }
            .padding(.horizontal, 18)
            .offset(y: -22)
        }
        .padding(.horizontal, -6)
        .accessibilityHidden(true)
    }
}

/// A small flag on a stick above a roof corner.
struct Pennant: View {
    let colour: Color

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Theme.woodDark).frame(width: 3, height: 24)
            Path { path in path.addLines([.zero, CGPoint(x: 22, y: 6.5), CGPoint(x: 0, y: 13)]) }
                .fill(colour)
                .frame(width: 22, height: 13)
                .offset(x: 3)
        }
        .frame(width: 25, height: 24, alignment: .topLeading)
    }
}

/// A round wooden pole of a stall.
struct Pole: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(LinearGradient(stops: [.init(color: Theme.woodDark, location: 0), .init(color: Color(hex: 0x8A5E3C), location: 0.45),
                                         .init(color: Color(hex: 0x5A3B27), location: 1)], startPoint: .leading, endPoint: .trailing))
            .frame(width: 12)
    }
}

/// The striped cloth behind the moment (web `.boothin`).
struct BackWall: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            var x = 0.0
            var index = 0
            while x < size.width {
                context.fill(Path(CGRect(x: x, y: 0, width: 30, height: size.height)),
                             with: .color(Color(hex: index.isMultiple(of: 2) ? 0xE9DDBE : 0xD9C9A2)))
                x += 30
                index += 1
            }
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 60)), with: .linearGradient(
                Gradient(colors: [Color(hex: 0x140A04).opacity(0.35), .clear]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: 60)))
            if scheme == .dark {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x0C0E28).opacity(0.46)))
            }
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
        .overlay(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4).strokeBorder(Theme.woodDark.opacity(0.35), lineWidth: 2))
    }
}

/// Planked wood with grain, for the counter and the podium (web `.counter`).
struct Planks: View {
    var spacing = 18.0

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [Theme.woodLight, Theme.woodMid]), startPoint: .zero,
                             endPoint: CGPoint(x: 0, y: size.height)))
            var y = spacing
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1.5)),
                             with: .color(Color(hex: 0x281608).opacity(0.45)))
                y += spacing + 1.5
            }
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 3)), with: .color(Color(hex: 0xFFE6BE).opacity(0.25)))
        }
    }
}

/// The wooden counter with its red sign.
struct Counter: View {
    let sign: String

    var body: some View {
        Planks()
            .frame(height: 58)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .shadow(color: .black.opacity(0.35), radius: 9, y: 10)
            .overlay { Plaque(text: sign, size: 23) }
    }
}

/// A red sign with a gold edge, slightly askew (web `.counter span`, `.modechip`, `.modeplaque`).
struct Plaque: View {
    let text: String
    var size = 18.0

    var body: some View {
        Text(text)
            .font(.fair(size, relativeTo: .headline))
            .foregroundStyle(Theme.paleGold)
            .padding(.horizontal, 18)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 4).fill(Theme.red))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.gold, lineWidth: 2))
            .shadow(color: .black.opacity(0.4), radius: 2.5, y: 3)
            .rotationEffect(.degrees(-1.5))
    }
}

/// A burst of paper bits from the centre whenever `trigger` changes. Off with Reduce Motion.
struct Confetti: View {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flying = false
    @State private var bits: [Bit] = []

    struct Bit: Identifiable {
        let id: Int
        let colour: Color
        let dx: Double
        let dy: Double
        let spin: Double
    }

    var body: some View {
        ZStack {
            ForEach(bits) { bit in
                Rectangle()
                    .fill(bit.colour)
                    .frame(width: 7, height: 11)
                    .rotationEffect(.degrees(flying ? bit.spin : 0))
                    .offset(x: flying ? bit.dx : 0, y: flying ? bit.dy : 0)
                    .opacity(flying ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) {
            guard !reduceMotion else { return }
            let colours = [Theme.red, Theme.gold, Theme.green, Theme.blue, Theme.cream]
            bits = (0..<46).map { index in
                let angle = Double.random(in: 0..<(2 * .pi))
                let distance = Double.random(in: 120...260)
                return Bit(id: index, colour: colours[index % colours.count], dx: cos(angle) * distance,
                           dy: sin(angle) * distance - 40, spin: Double.random(in: -360...360))
            }
            flying = false
            withAnimation(.easeOut(duration: 1.3)) { flying = true }
        }
    }
}

/// Anzahl · Boxen · Karten: where the draw stands, numbered; done steps can be revisited (web `.steps`).
struct StepBar: View {
    let flow: DrawFlow

    var body: some View {
        HStack(spacing: 6) {
            ForEach(DrawFlow.Stage.allCases, id: \.self) { stage in
                let current = stage == flow.stage
                let done = stage.rawValue < flow.stage.rawValue
                Button { flow.go(to: stage) } label: {
                    HStack(spacing: 8) {
                        Text(done ? "✓" : "\(stage.rawValue + 1)")
                            .accessibilityLabel(done ? t("done") : "\(stage.rawValue + 1)")
                            .font(.fair(15, relativeTo: .subheadline))
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(done ? Theme.green : current ? Theme.gold : Theme.sunk))
                            .foregroundStyle(done ? Color.white : current ? Theme.goldInk : Theme.muted)
                        Text(label(stage, done: done))
                            .font(.text(14, relativeTo: .subheadline).weight(.heavy))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(current ? Theme.royalInk : done ? Theme.text : Theme.muted)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 12).fill(current ? Theme.royal : Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line, lineWidth: current ? 0 : 1))
                    .shadow(color: Theme.woodDark.opacity(0.12), radius: 6, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(flow.busy || !flow.canReach(stage))
                .accessibilityAddTraits(current ? .isSelected : [])
            }
        }
    }

    private func label(_ stage: DrawFlow.Stage, done: Bool) -> String {
        if stage == .wheel, flow.manual { return t("stManual") }
        if stage == .wheel, done, let count = flow.count { return "\(count) " + t(count == 1 ? "oneBox" : "nBoxes") }
        return t(["st1", "st2", "st3"][stage.rawValue])
    }
}

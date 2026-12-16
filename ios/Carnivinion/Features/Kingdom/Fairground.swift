import SwiftUI

/// A box's round coat of arms, exported from the web app (`Emblems.xcassets`).
struct Emblem: View {
    let box: String
    var size: CGFloat = 40

    var body: some View {
        Image("emblem-\(box)")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The pennant band under the header.
struct Bunting: View {
    private let colours = [Theme.red, Theme.gold, Theme.blue, Theme.green]

    var body: some View {
        Canvas { context, size in
            var rope = Path()
            rope.move(to: CGPoint(x: 0, y: 3))
            rope.addLine(to: CGPoint(x: size.width, y: 3))
            context.stroke(rope, with: .color(Theme.woodDark), lineWidth: 2)
            let width = 26.0
            for index in 0...Int(size.width / width) {
                let x = Double(index) * width + 3
                var flag = Path()
                flag.move(to: CGPoint(x: x, y: 3))
                flag.addLine(to: CGPoint(x: x + width - 6, y: 3))
                flag.addLine(to: CGPoint(x: x + (width - 6) / 2, y: size.height))
                flag.closeSubpath()
                context.fill(flag, with: .color(colours[index % colours.count]))
            }
        }
        .frame(height: 20)
        .accessibilityHidden(true)
    }
}

/// Striped roof of a stall, scalloped at the bottom.
struct Awning: View {
    var body: some View {
        Canvas { context, size in
            let stripes = 10
            let width = size.width / Double(stripes)
            let roof = size.height - 12
            for index in 0..<stripes {
                let x = Double(index) * width
                var stripe = Path(CGRect(x: x, y: 0, width: width, height: roof))
                stripe.addEllipse(in: CGRect(x: x, y: roof - 12, width: width, height: 24))
                context.fill(stripe, with: .color(index.isMultiple(of: 2) ? Theme.red : Theme.cream))
            }
            context.stroke(Path(CGRect(x: 0, y: 0, width: size.width, height: roof)), with: .color(Theme.woodDark), lineWidth: 2)
        }
        .frame(height: 46)
        .accessibilityHidden(true)
    }
}

/// A stall: awning on top, wooden back wall with the moment inside, a sign at the bottom.
struct Booth<Content: View>: View {
    var sign: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Awning()
            content
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(colors: [Theme.wood, Theme.woodDark], startPoint: .top, endPoint: .bottom)
                )
                .overlay(Rectangle().strokeBorder(Theme.woodDark, lineWidth: 3))
            if let sign {
                Text(sign)
                    .font(.fair(20, relativeTo: .headline))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.cream))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.gold, lineWidth: 2))
                    .offset(y: -12)
            }
        }
        .padding(.horizontal, 6)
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

/// Anzahl · Boxen · Karten: where the draw stands; done steps can be revisited.
struct StepBar: View {
    @Environment(AppModel.self) private var model
    let flow: DrawFlow

    var body: some View {
        HStack(spacing: 8) {
            ForEach(DrawFlow.Stage.allCases, id: \.self) { stage in
                let current = stage == flow.stage
                let done = stage.rawValue < flow.stage.rawValue
                Button { flow.go(to: stage) } label: {
                    HStack(spacing: 6) {
                        Group {
                            if done {
                                Image(systemName: "checkmark").accessibilityHidden(true)
                            } else {
                                Text("\(stage.rawValue + 1)")
                            }
                        }
                        .font(.caption.weight(.bold))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(done ? Palette.good : current ? Theme.gold : Palette.softFill))
                        .foregroundStyle(done ? Color.white : Theme.ink)
                        Text(label(stage, done: done))
                            .font(.text(14, relativeTo: .subheadline).weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(RoundedRectangle(cornerRadius: 10).fill(current ? Palette.accentFill.opacity(0.15) : Palette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(current ? Palette.accent : Palette.line))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Palette.text)
                .disabled(flow.busy || !flow.canReach(stage))
                .accessibilityAddTraits(current ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func label(_ stage: DrawFlow.Stage, done: Bool) -> String {
        if stage == .wheel, done, let count = flow.count { return "\(count) " + t(count == 1 ? "oneBox" : "nBoxes") }
        return t(["st1", "st2", "st3"][stage.rawValue])
    }
}

/// A button of the bottom bar; the main one is filled red with a gold edge (docs/DESIGN.md section 7).
struct FairButton: View {
    let title: String
    var primary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.text(17, relativeTo: .headline).weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, minHeight: 46)
                .foregroundStyle(primary ? Color.white : Theme.ink)
                .background(RoundedRectangle(cornerRadius: 12).fill(primary ? Theme.red : Theme.cream))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(primary ? Theme.gold : Theme.woodLight, lineWidth: 2))
                .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(primary ? "primaryAction" : "")
    }
}

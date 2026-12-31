import SwiftUI

/// A cream panel in a double wooden frame (web `.panel`). Its rows draw dashed lines between them.
/// The frame lies inside its bounds, so a panel lines up with the page margin like any other block.
struct Panel<Content: View>: View {
    /// The width of the wooden frame around the cream.
    static var frame: CGFloat { 5 }
    /// Where text inside a panel starts, measured from the panel's outer edge; headings and hints line up with it.
    static var textInset: CGFloat { frame + Theme.Space.m }

    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.bottom, -1)   // hides the last row's dashed line, like `.row:last-child`
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 11.5).strokeBorder(Theme.woodMid, lineWidth: 3).padding(-3))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Theme.woodDark, lineWidth: 2).padding(-5))
            // from the frame's shape behind, not from the panel with all its rows (#79)
            .background {
                RoundedRectangle(cornerRadius: 13).fill(Theme.woodDark).padding(-5).shadow(color: .black.opacity(0.25), radius: 10, y: 10)
            }
            .padding(Self.frame)
    }
}

/// One line of a panel (web `.row`): optional emblem, label with a small hint, the control on the right.
/// `hint` is what the player needs to see (a state, a date); an explanation is `info`, folded behind a small ⓘ.
struct PanelRow<Trailing: View>: View {
    var title: String
    var hint = ""
    var info = ""
    var emblem: String?
    @ViewBuilder var trailing: Trailing
    /// 150 points at the usual text size; grows with the text, so large words are not broken.
    @ScaledMetric private var minLabel: CGFloat = 150
    @State private var infoOpen = false

    var body: some View {
        // one line when it fits, else the controls wrap under the label (web `.row{flex-wrap:wrap}`)
        RowLayout(minLabel: minLabel) {
            HStack(spacing: Theme.Space.m) { label }
            HStack(spacing: Theme.Space.s) { trailing }
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.s)
        .frame(minHeight: 56)
        .overlay(alignment: .bottom) { DashedLine() }
    }
}

private extension PanelRow {
    @ViewBuilder var label: some View {
        if let emblem { Emblem(box: emblem, size: 36) }
        if !title.isEmpty || !hint.isEmpty {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: Theme.Space.s) {
                    if !title.isEmpty { WholeWords(title).font(.text(16.5).weight(.semibold)) }
                    if !info.isEmpty { infoButton }
                }
                if infoOpen { Text(info).font(.text(14)).foregroundStyle(Theme.muted) }
                if !hint.isEmpty { Text(hint).font(.text(14)).foregroundStyle(Theme.muted) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    var infoButton: some View {
        Button { withAnimation { infoOpen.toggle() } } label: {
            Image(systemName: infoOpen ? "info.circle.fill" : "info.circle")
                .font(.system(size: 16))
                .foregroundStyle(Theme.muted)
                .contentShape(HitArea(dx: 14, dy: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Info: \(title)")
        .accessibilityValue(t(infoOpen ? "expanded" : "collapsed"))
    }
}

/// A panel row that opens in place (DESIGN §9 "Fold"): name, an optional count and a chevron; a control beside it stays its own.
struct FoldRow<Trailing: View, Content: View>: View {
    let title: String
    var count = ""
    var emblem: String?
    @ViewBuilder let trailing: Trailing
    @ViewBuilder let content: Content
    @State private var open = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {   // one view, so a sheet set on the row is not set on each line of it
            header
            if open { content }
        }
        .clipped()   // the content unrolls with the row's height instead of lying over the rows below
    }

    private var header: some View {
        // at the largest text sizes the control drops under a name it would squeeze
        let layout = typeSize.isAccessibilitySize && Trailing.self != EmptyView.self
            ? AnyLayout(RowLayout(minLabel: .infinity)) : AnyLayout(HStackLayout(spacing: Theme.Space.m))
        return layout {
            foldButton
            trailing
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.s)
        .frame(minHeight: 56)
        .overlay(alignment: .bottom) { DashedLine() }
    }

    private var foldButton: some View {
        HStack(spacing: Theme.Space.m) {
            if let emblem { Emblem(box: emblem, size: 36) }
            Button { withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { open.toggle() } } label: {
                HStack(spacing: Theme.Space.s) {
                    WholeWords(title).font(.text(16.5).weight(.semibold)).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if !count.isEmpty { Text(count).font(.text(15)).foregroundStyle(Theme.muted) }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(t(open ? "expanded" : "collapsed"))
            .accessibilityIdentifier("fold-" + (emblem ?? title))
        }
    }
}

/// A panel row that opens a sheet: the whole row is the button.
struct LinkRow: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PanelRow(title: title) {
                Image(systemName: "chevron.right").foregroundStyle(Theme.muted).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Label and controls side by side; the controls drop under the label when the label would get narrower than `minLabel`
/// (or than itself, when it is shorter). Dropped controls wider than the row get the row's width and wrap, never run off.
struct RowLayout: Layout {
    let minLabel: CGFloat
    private let gap = Theme.Space.m

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        let controls = subviews[1].sizeThatFits(.unspecified)
        if fitsBeside(controls, subviews, in: width) {
            let label = subviews[0].sizeThatFits(ProposedViewSize(width: width - controls.width - gap, height: nil))
            return CGSize(width: width, height: max(label.height, controls.height))
        }
        let label = subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let dropped = subviews[1].sizeThatFits(ProposedViewSize(width: min(controls.width, width), height: nil))
        return CGSize(width: width, height: (label.height > 0 ? label.height + Theme.Space.s : 0) + dropped.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let controls = subviews[1].sizeThatFits(.unspecified)
        if fitsBeside(controls, subviews, in: bounds.width) {
            let labelWidth = bounds.width - controls.width - gap
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                              proposal: ProposedViewSize(width: labelWidth, height: nil))
            subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .unspecified)
        } else {
            subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
            subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.maxY), anchor: .bottomTrailing,
                              proposal: ProposedViewSize(width: min(controls.width, bounds.width), height: nil))
        }
    }

    private func fitsBeside(_ controls: CGSize, _ subviews: Subviews, in width: CGFloat) -> Bool {
        width - controls.width - gap >= min(minLabel, subviews[0].sizeThatFits(.unspecified).width)
    }
}

/// The dashed divider under a panel row.
struct DashedLine: View {
    var body: some View {
        Line()
            .stroke(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .frame(height: 1)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.addLines([CGPoint(x: 0, y: rect.midY), CGPoint(x: rect.maxX, y: rect.midY)]) }
        }
    }
}

/// A panel row with the wooden switch.
struct SwitchRow: View {
    let title: String
    var info = ""
    @Binding var isOn: Bool

    var body: some View {
        PanelRow(title: title, info: info) { WoodSwitch(isOn: $isOn, label: title) }
    }
}

/// A panel row with − n + (web `.stepper`).
struct StepperRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        PanelRow(title: title) {
            HStack(spacing: 6) {
                step("−", -1)
                Text("\(value)").font(.fair(21)).frame(minWidth: 26).rolls(Double(value))
                step("+", 1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue("\(value)")
            .accessibilityAdjustableAction { value = clamp(value + ($0 == .increment ? 1 : -1)) }
        }
    }

    private func clamp(_ n: Int) -> Int { min(range.upperBound, max(range.lowerBound, n)) }

    private func step(_ label: String, _ by: Int) -> some View {
        Button { FairAudio.shared.play(.wood(on: true)); withAnimation { value = clamp(value + by) } } label: {
            Text(label)
                .font(.text(18).weight(.heavy))
                .foregroundStyle(Theme.goldInk)
                .frame(width: 34, height: 34)
                .background(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 9, bottomTrailingRadius: 9,
                                                   topTrailingRadius: 4).fill(Theme.lightWood))
                .shadow(color: .black.opacity(0.45), radius: 1.5, y: 2)
                .contentShape(HitArea(dx: 5, dy: 5))
        }
        .buttonStyle(PressStyle())
    }
}

/// The web's wooden switch: a brass-studded slider in a dark groove, green when on (web `.toggle`).
struct WoodSwitch: View {
    @Binding var isOn: Bool
    var label = ""
    /// Counts the taps, so "all promos" is felt once and not once for each switch it moves.
    @State private var taps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button { isOn.toggle(); taps += 1; FairAudio.shared.play(.wood(on: isOn)) } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: 7)
                    .fill(LinearGradient(colors: isOn ? [Color(hex: 0x2E5A2A), Theme.green] : [Theme.woodDark, Theme.woodMid],
                                         startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.6), radius: 2.5, y: 2)
                RoundedRectangle(cornerRadius: 5)
                    .fill(Theme.lightWood)
                    .overlay(Circle().fill(Color(hex: 0x9A7020)).frame(width: 7))
                    .overlay(Circle().fill(Color(hex: 0xF3D27A)).frame(width: 5))
                    .frame(width: 26, height: 24)
                    .shadow(color: .black.opacity(0.5), radius: 1.5, y: 2)
                    // stretched while it slides, squashed where it hits the end of the groove (#159)
                    .keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? false : isOn) { knob, stretch in
                        knob.scaleEffect(x: stretch, y: 2 - stretch)
                    } keyframes: { _ in
                        CubicKeyframe(1.25, duration: 0.08)
                        CubicKeyframe(0.85, duration: 0.1)
                        SpringKeyframe(1.0, duration: 0.3)
                    }
                    .padding(3)
            }
            .frame(width: 58, height: 30)
            .contentShape(HitArea(dy: 7))
            .animation(.spring(duration: 0.18, bounce: 0.4), value: isOn)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .accessibilityRepresentation { Toggle(label, isOn: Binding(get: { isOn }, set: { isOn = $0; taps += 1 })) }
    }
}

/// A small market-stall button (web `.btn.small`): striped edge on top, wooden rim.
struct StallButtonStyle: ButtonStyle {
    var current = false
    /// Red text for deleting (web `.btn.danger`).
    var danger = false
    @Environment(\.dynamicTypeSize) private var typeSize

    func makeBody(configuration: Configuration) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 10, bottomTrailingRadius: 10, topTrailingRadius: 4)
        configuration.label
            .font(.text(15, relativeTo: .subheadline).weight(.bold))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)   // the largest text wraps
            .foregroundStyle(current ? Color.white : danger ? Theme.redText : Theme.text)
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 7)
            .background(current ? Theme.red : Theme.surface)
            .overlay(alignment: .top) {
                Stripes(colours: [current ? Theme.gold : Theme.red, Color(hex: 0xF1E6C8)], width: 9).frame(height: 6)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Theme.wood, lineWidth: 1.5))
            .shadow(color: .black.opacity(current ? 0.35 : 0.2), radius: 1.5, y: 2)
            .contentShape(HitArea(dy: 4))
            .offset(y: configuration.isPressed ? 2 : 0)
            .onChange(of: configuration.isPressed) { _, pressed in if !pressed { FairAudio.shared.play(.tap) } }
    }
}

/// Where a small wooden control takes a tap: what is drawn plus some room around it, so the target is 44 points
/// without making the control bigger.
struct HitArea: Shape {
    var dx: CGFloat = 0
    var dy: CGFloat

    func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: -dx, dy: -dy)) }
}

/// A big title on the sky for a settings group (web `.cathead`) and a smaller one for a section inside it (web `.subhead`).
/// Every section reads heading → panel → optional hint; the heading's text lines up with the text in the panel.
struct GroupTitle: View {
    let title: String
    var small = false
    /// Right under the group's big title: no space of its own above, so every group starts the same.
    var first = false

    var top: CGFloat { first ? 0 : small ? Theme.Space.xl : Theme.Space.xxl }

    var body: some View {
        WholeWords(title)
            .font(small ? .card(18) : .fair(27))
            .foregroundStyle(Theme.text)
            .halo()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Panel<EmptyView>.textInset)
            .padding(.top, top)
            .padding(.bottom, Theme.Space.s)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A muted note under a panel (web `.hint`), or between its title and the panel, its text in line with the panel's.
struct PanelHint: View {
    let text: String
    var underTitle = false

    var body: some View {
        Text(text)
            .font(.text(14.5))
            .foregroundStyle(Theme.muted)
            .halo()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Panel<EmptyView>.textInset)
            .padding(underTitle ? .bottom : .top, Theme.Space.s)
    }
}

/// A sheet's title in the fairground's title type, in the middle of its bar (ParchmentSheet, the card view).
struct SheetTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.fair(21, relativeTo: .headline))
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A sheet on parchment with a title and a ✕ (DESIGN §11): the page margin around, the parts a step apart.
struct ParchmentSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.m) { content }
                    .padding(Theme.Space.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.surface)
            .foregroundStyle(Theme.text)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // red like every sheet's ✕, also in a sheet opened from this one's text colour (the score pad)
                    Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(Theme.redText).accessibilityHidden(true) }
                        .accessibilityLabel(t("closeS"))
                }
                ToolbarItem(placement: .principal) { SheetTitle(title: title) }
            }
        }
        .presentationDetents([.large])
    }
}

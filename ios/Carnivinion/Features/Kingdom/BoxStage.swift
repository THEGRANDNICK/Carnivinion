import SwiftUI

/// Step 2: which boxes – the box toss. The owned boxes stand like tin cans in pyramids of 3-2-1 on shelves;
/// drawn ones light up and lift, the rest tip back (web `.boxgrid.cans`).
struct BoxStage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.verticalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    let flow: DrawFlow
    let wish: () -> Void
    /// A hit can's emblem flies into the row of drawn boxes (#20).
    @Namespace private var flight
    /// The boxes already hit when this page came up: they do not fly again.
    @State private var there: [String]?

    /// Still under Reduce Motion and in Low Power Mode.
    private var flies: Bool { !reduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled }

    var body: some View {
        let title = StageTitle(title: t("q2"), lead: "\(flow.count ?? 1) " + t("q2l"))
        Group {
            if flow.manual {
                VStack(spacing: 8) {
                    // no question and no lead: the tiles say it; the game mode hangs on the right under the music
                    // button, so the boxes start high up (owner 2026-12-19); the kingdom of the day on its left (#88)
                    // at the largest text sizes one under the other, so neither is squeezed
                    let signs = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
                    signs {
                        DailySign()
                        if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                        ModeMenu().layoutPriority(1)
                    }
                    .padding(.leading, 6)
                    .padding(.top, -6)
                    Button(action: wish) {
                        Label(t("wishBar"), systemImage: "magnifyingglass")
                            .font(.text(16)).foregroundStyle(Theme.muted)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .frame(maxWidth: 760, minHeight: 44, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 22).fill(Theme.surface))
                    }
                    .buttonStyle(PressStyle())
                    .padding(.horizontal, 4)
                    .accessibilityIdentifier("wishBar")
                    boxGrids
                        // the question is gone from the screen; VoiceOver still says what the tiles are for
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(t("q2m"))
                    // the other boxes are ticked in Optionen › Sammlung, the first group there
                    Button(t("myBoxes") + " ▸") { model.tab = .settings }
                        .buttonStyle(StallButtonStyle())
                        .accessibilityIdentifier("myBoxes")
                }
            } else if sizeClass == .compact {
                // a phone sideways (#22): the question and the drawn boxes beside the cans, which stand without their booth
                // the drawn boxes take the question's place at the top: together they would run behind the tab bar
                HStack(alignment: flow.hit.isEmpty ? .center : .top, spacing: 20) {
                    Group {
                        if flow.hit.isEmpty { title.lineLimit(2).minimumScaleFactor(0.5) } else {
                            picked.padding(.top, StageTitle.top).transition(flies ? .identity : .opacity)   // the first emblem flies too
                        }
                    }
                    .frame(width: 240)
                        // the largest text would run behind the tab bar while the cans fall
                        .dynamicTypeSize(...(typeSize.isAccessibilitySize ? .xLarge : .xxxLarge))
                    cans
                }
            } else {
                VStack(spacing: 8) {
                    title
                    picked.zIndex(1)   // over the booth's wall while an emblem flies
                    Booth(sign: t("canSign")) { cans }
                }
            }
        }
        .onAppear { there = flow.hit }
        .onChange(of: flow.hit.isEmpty) { _, empty in if empty { there = [] } }   // drawn again: all of them fly
        // each box hit; by hand each tap, on and off
        .sensoryFeedback(.impact(weight: .light), trigger: flow.hit.count) { old, new in flow.manual || new > old }
    }

    /// Choosing by hand: every owned box as a tile with its emblem and name, two or more a row.
    /// The fan cards and own boxes stand under the printed expansions, apart from them (owner 2026-12-23).
    private var boxGrids: some View {
        let extras = model.playableBoxes.filter(CardData.isExtraBox)
        return VStack(spacing: 0) {
            boxGrid(model.playableBoxes.filter { !CardData.isExtraBox($0) })
            if !extras.isEmpty {
                GroupTitle(title: t("extraBoxes"), small: true)
                boxGrid(extras)
            }
        }
    }

    private func boxGrid(_ boxes: [String]) -> some View {
        let tile: CGFloat = typeSize.isAccessibilitySize ? 280 : 160
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: tile), spacing: Theme.Space.m)], spacing: Theme.Space.m) {
            ForEach(boxes, id: \.self) { id in
                let chosen = flow.hit.contains(id)
                Button { flow.toggleBox(id) } label: {
                    HStack(spacing: 10) {
                        Emblem(box: id, size: 40, wash: 0.25)   // light with a dark rim, a breath of the box's colour (owner)
                        WholeWords(model.boxName(id))
                            .font(.text(16).weight(.heavy))
                            .foregroundStyle(Theme.text)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: typeSize.isAccessibilitySize ? 44 : 0)   // the large name stays clear of the tick
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    // frosted glass (#30): the fair shows through blurred, the name stays readable; a ticked box glows in its emblem's colour
                    .background {
                        let tile = RoundedRectangle(cornerRadius: 12)
                        ZStack {
                            tile.fill(.thinMaterial)
                            tile.fill(chosen ? EmblemTint.of(id).opacity(0.25) : Theme.surface.opacity(0.35))
                        }
                        .opacity(chosen ? 0.8 : 1)   // a ticked tile as see-through as the others, the fair behind it (owner)
                        // on the tile's shape, not on the tile with its text and emblem: much less to draw per frame
                        .shadow(color: Theme.woodDark.opacity(chosen ? 0.25 : 0.1), radius: 6, y: 4)
                    }
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(chosen ? EmblemTint.of(id) : Theme.wood.opacity(0.4),
                                                                              lineWidth: chosen ? 3 : 1))
                    .overlay(alignment: .topTrailing) {
                        TickRing(on: chosen, size: 18).padding(6)
                    }
                    .opacity(chosen || flow.hit.isEmpty ? 1 : 0.8)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
        .padding(.bottom, Theme.Space.s)
        // as wide as the tiles need (about 200 each), so one or two boxes stand in the middle under the centred heading
        .frame(maxWidth: min(760, CGFloat(model.playableBoxes.count) * (typeSize.isAccessibilitySize ? 380 : 200)))
        .frame(maxWidth: .infinity)
    }

    /// The box toss: the cans on their shelves.
    private var cans: some View {
        ZStack {
            WrapLayout(spacing: 16) {
                ForEach(Array(pyramids.enumerated()), id: \.offset) { _, pyramid in
                    VStack(spacing: 3) {
                        ForEach(Array(pyramid.enumerated()), id: \.offset) { _, tier in
                            HStack(spacing: 3) { ForEach(tier, id: \.self) { can($0) } }
                        }
                        shelf
                    }
                    .fixedSize()
                }
            }
            .padding(.vertical, 6)
            Confetti(trigger: flow.celebration)
        }
    }

    /// The drawn boxes so far (web `.pickedbox`).
    private var picked: some View {
        Group {
            if typeSize.isAccessibilitySize {   // a long name wraps instead of running off the screen
                VStack(spacing: 6) { ForEach(flow.hit, id: \.self) { pickedBox($0) } }
            } else {
                FlowRow(items: flow.hit) { pickedBox($0) }
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 12)
        .boxSheets()
    }

    private func pickedBox(_ id: String) -> some View {
        HStack(spacing: 8) {
            Emblem(box: id, size: 34).matchedGeometryEffect(id: id, in: flight)
                .modifier(ArcIn(on: flies && there.map { !$0.contains(id) } ?? false))   // in a curve
            WholeWords(model.boxName(id)).font(.text(16).weight(.heavy)).foregroundStyle(Theme.text)
        }
        .padding(.leading, 5)
        .padding(.trailing, 14)
        .padding(.vertical, 5)
        .background(Capsule().fill(Theme.surface))
        .shadow(color: Theme.woodDark.opacity(0.15), radius: 6, y: 4)
        .transition(flies ? .identity : .scale.combined(with: .opacity))   // the emblem flies, the rest stands there
    }

    /// Groups of six owned boxes as top, middle and bottom tier (web `pyramids`).
    private var pyramids: [[[String]]] {
        let owned = model.playableBoxes
        return stride(from: 0, to: owned.count, by: 6).map { start in
            let group = Array(owned[start..<min(start + 6, owned.count)])
            let tiers = [Array(group.dropFirst(5).prefix(1)), Array(group.dropFirst(3).prefix(2)), Array(group.prefix(3))]
            return tiers.filter { !$0.isEmpty }
        }
    }

    private var shelf: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(LinearGradient(colors: [Theme.woodLight, Color(hex: 0x5A3B27)], startPoint: .top, endPoint: .bottom))
            .frame(height: 12)
            .padding(.horizontal, -12)
            .shadow(color: .black.opacity(0.35), radius: 3, y: 5)
    }

    /// The round rim at the top and bottom of a can.
    private func lid(_ rim: LinearGradient) -> some View {
        Ellipse().fill(rim).frame(height: 8).overlay(Ellipse().strokeBorder(.black.opacity(0.3)))
    }

    private func can(_ id: String) -> some View {
        let chosen = flow.hit.contains(id)
        let lit = flow.lit == id
        let done = !flow.busy && flow.boxes != nil && !flow.manual
        let silver = LinearGradient(stops: [.init(color: Color(hex: 0x7E868D), location: 0), .init(color: Color(hex: 0xE9EDF0),
            location: 0.28),
                                            .init(color: Color(hex: 0xBCC3C9), location: 0.55), .init(color: Color(hex: 0x8A9299),
                                                location: 0.85),
                                            .init(color: Color(hex: 0x6E767D), location: 1)], startPoint: .leading, endPoint: .trailing)
        let rim = LinearGradient(stops: [.init(color: Color(hex: 0x9AA2A8), location: 0), .init(color: Color(hex: 0xF2F4F6), location: 0.4),
                                         .init(color: Color(hex: 0xA5ADB3), location: 1)], startPoint: .leading, endPoint: .trailing)
        return ZStack {
            RoundedRectangle(cornerRadius: 3).fill(silver)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.black.opacity(0.25), lineWidth: 1))
                .overlay(alignment: .top) { lid(rim).offset(y: -4) }
                .overlay(alignment: .bottom) { lid(rim).offset(y: 4) }
                .padding(.vertical, 4)
            Emblem(box: id, size: 36, tint: Theme.ink)   // on the fixed silver can
            // a copy that takes off: gone once the can is hit, so the emblem in the row comes from here
            if flies && !chosen { Emblem(box: id, size: 36, tint: Theme.ink).matchedGeometryEffect(id: id, in: flight) }
        }
        .frame(width: 44, height: 56)
        .shadow(color: chosen ? Color(hex: 0xF2B632).opacity(0.95) : .clear, radius: 8)
        .rotationEffect(.degrees(lit ? -8 : done && !chosen ? 12 : 0))
        .scaleEffect(chosen ? 1.1 : lit ? 1.08 : 1)
        .offset(y: chosen ? -8 : lit ? -4 : done && !chosen ? 4 : 0)
        .opacity(done && !chosen ? 0.35 : flow.manual && !chosen ? 0.7 : 1)
        .animation(.spring(duration: 0.3), value: lit)
        .contentShape(Rectangle())
        .onTapGesture { flow.toggleBox(id) }
        .allowsHitTesting(flow.manual)
        .accessibilityElement()
        .accessibilityLabel(model.boxName(id))
        .accessibilityAddTraits(flow.manual ? chosen ? [.isButton, .isSelected] : .isButton : chosen ? .isSelected : [])
    }
}

/// Items in rows that wrap, centred.
struct FlowRow<Item: Hashable, Content: View>: View {
    let items: [Item]
    @ViewBuilder let content: (Item) -> Content

    var body: some View {
        WrapLayout(spacing: 6) {
            ForEach(items, id: \.self) { content($0) }
        }
    }
}

/// A centred wrapping layout for chips, cans and piles; items of a row stand on one line at the bottom.
struct WrapLayout: Layout {
    var spacing: CGFloat
    /// Space between rows; the same as between items unless given.
    var lineSpacing: CGFloat?
    /// Rows start at the left edge instead of being centred.
    var leading = false
    /// Items of a row line up at their tops instead of their bottoms.
    var top = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + (lineSpacing ?? spacing) * CGFloat(max(0, rows.count - 1))
        // an unbounded proposal (a row measuring its children) gets the widest row, never an infinite width
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? rows.map(\.width).max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = leading ? bounds.minX : bounds.midX - row.width / 2
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: top ? y : y + row.height - size.height), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + (lineSpacing ?? spacing)
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if needed > width && !row.indices.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

/// The colour of a box's exported emblem: its disc, read once from the picture just inside the gold rim.
enum EmblemTint {
    @MainActor private static var cache: [String: Color] = [:]

    @MainActor private static var rgbs: [String: (Double, Double, Double)] = [:]

    @MainActor static func of(_ box: String) -> Color {
        if let colour = cache[box] { return colour }
        let colour = rgb(box).map { Color(red: $0.0, green: $0.1, blue: $0.2) } ?? Theme.gold
        cache[box] = colour
        return colour
    }

    /// The box's colour darker (`factor` 0.5: half as bright), for a symbol on a light tile and its shadow.
    @MainActor static func shade(_ box: String, _ factor: Double) -> Color {
        guard let c = rgb(box) else { return Theme.gold }
        return Color(red: c.0 * factor, green: c.1 * factor, blue: c.2 * factor)
    }

    /// White with `amount` of the box's colour in it (0.25: a breath of colour).
    @MainActor static func wash(_ box: String, _ amount: Double) -> Color {
        guard let c = rgb(box) else { return .white }
        func mix(_ v: Double) -> Double { 1 - (1 - v) * amount }
        return Color(red: mix(c.0), green: mix(c.1), blue: mix(c.2))
    }

    /// The box's colour lighter, so a dark box colour (Nocturne's navy) still shows on the night's dark tile.
    @MainActor static func light(_ box: String) -> Color {
        guard let c = rgb(box) else { return Theme.gold }
        func up(_ v: Double) -> Double { v + (1 - v) * 0.45 }
        return Color(red: up(c.0), green: up(c.1), blue: up(c.2))
    }

    @MainActor private static func rgb(_ box: String) -> (Double, Double, Double)? {
        if let known = rgbs[box] { return known }
        guard let image = UIImage(named: Emblem.asset(box))?.cgImage, let rgb = disc(of: image) else { return nil }
        rgbs[box] = rgb
        return rgb
    }

    /// The pixel a fifth in from the left edge, half way down: on the coloured disc, past the rim, beside the icon.
    private static func disc(of image: CGImage) -> (Double, Double, Double)? {
        // the context owns its pixel: an array handed in with & is only valid during the call
        guard let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let width = CGFloat(image.width), height = CGFloat(image.height)
        context.draw(image, in: CGRect(x: -width * 0.2, y: -height * 0.5, width: width, height: height))
        guard let data = context.data else { return nil }
        let pixel = data.bindMemory(to: UInt8.self, capacity: 4)
        guard pixel[3] > 200 else { return nil }
        return (Double(pixel[0]) / 255, Double(pixel[1]) / 255, Double(pixel[2]) / 255)
    }
}

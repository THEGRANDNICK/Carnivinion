import SwiftUI

/// Step 2: which boxes – the box toss. The owned boxes stand like tin cans in pyramids of 3-2-1; hit ones tip over.
struct BoxStage: View {
    @Environment(AppModel.self) private var model
    let flow: DrawFlow

    var body: some View {
        VStack(spacing: 12) {
            StageTitle(title: t("q2"), lead: "\(flow.count ?? 1) " + t("q2l"))
            if !flow.busy { ModeMenu() }
            picked
            Booth(sign: t("canSign")) {
                ZStack {
                    VStack(spacing: 18) {
                        ForEach(Array(pyramids.enumerated()), id: \.offset) { _, pyramid in
                            VStack(spacing: 2) {
                                ForEach(Array(pyramid.enumerated()), id: \.offset) { _, tier in
                                    HStack(spacing: 4) { ForEach(tier, id: \.self) { can($0) } }
                                }
                                Rectangle().fill(Theme.woodLight).frame(height: 6)
                            }
                        }
                    }
                    Confetti(trigger: flow.celebration)
                }
            }
        }
    }

    /// The drawn boxes so far, as chips with emblem and name.
    private var picked: some View {
        FlowRow(items: flow.hit) { id in
            HStack(spacing: 6) {
                Emblem(box: id, size: 24)
                Text(model.boxName(id)).font(.text(14).weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(Palette.surface))
            .overlay(Capsule().strokeBorder(Theme.gold))
            .transition(.scale.combined(with: .opacity))
        }
        .frame(minHeight: 32)
        .padding(.horizontal, 12)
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

    private func can(_ id: String) -> some View {
        let hit = flow.hit.contains(id)
        let lit = flow.lit == id
        return ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(LinearGradient(colors: [Color(hex: 0xD9DDE2), Color(hex: 0x8F969E), Color(hex: 0xC9CED4)],
                                     startPoint: .leading, endPoint: .trailing))
            Emblem(box: id, size: 46)
        }
        .frame(width: 64, height: 78)
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(lit ? Theme.gold : Theme.woodDark, lineWidth: lit ? 4 : 1.5))
        .shadow(color: lit ? Theme.gold : .clear, radius: 10)
        .rotationEffect(.degrees(hit ? 78 : 0), anchor: .bottomTrailing)
        .offset(x: hit ? 10 : 0, y: hit ? 8 : 0)
        .opacity(hit && !flow.busy && flow.boxes != nil ? 0.55 : 1)
        .accessibilityElement()
        .accessibilityLabel(model.boxName(id))
        .accessibilityAddTraits(hit ? .isSelected : [])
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

/// A centred wrapping layout for chips.
struct WrapLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.midX - row.width / 2
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + spacing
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

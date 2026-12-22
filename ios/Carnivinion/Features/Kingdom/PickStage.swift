import SwiftUI

/// Step 3 of "Selbst wählen": pick ten kingdom cards and any landscapes from the chosen boxes (web `renderPick`).
struct PickStage: View {
    @Environment(AppModel.self) private var model
    let flow: DrawFlow
    let width: CGFloat
    let open: (String) -> Void
    @State private var query = ""

    var body: some View {
        let pool = flow.pickPool
        let engine = model.engine()
        VStack(spacing: Theme.Space.m) {
            StageTitle(title: t("q3m"), lead: "\(flow.picks.count) / 10 \(t("q3ml"))")
            FlowRow(items: flow.picks) { key in
                Button("\(model.cardName(key)) ✕") { flow.togglePick(key, landscape: false) }
                    .buttonStyle(StallButtonStyle())
            }
            TextField(t("searchCards"), text: $query)
                .fairField()
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            ForEach(flow.boxes ?? [], id: \.self) { box in
                let inBox = Set(engine.boxCards(box))
                let cards = sorted(pool.kingdom.filter { inBox.contains($0) && matches($0) })
                if !cards.isEmpty {
                    section(cards, landscape: false) {
                        Emblem(box: box, size: 30)
                        Text(model.boxName(box))
                    }
                }
            }
            let lands = pool.landscapes.filter(matches).sorted { model.cardName($0) < model.cardName($1) }
            if !lands.isEmpty {
                section(lands, landscape: true) { Text(t("landsOpt")) }
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func section(_ cards: [String], landscape: Bool, @ViewBuilder title: () -> some View) -> some View {
        let columns = landscape ? 2 : 3
        let gap: CGFloat = 14
        let tile = (width - gap * CGFloat(columns - 1)) / CGFloat(columns) - 6
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                title()
                Text("\(cards.count)").foregroundStyle(Theme.muted)
            }
            .font(.fair(20))
            .foregroundStyle(Theme.text)
            .halo()
            .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: columns), spacing: Theme.Space.l) {
                ForEach(cards, id: \.self) { key in tileView(key, landscape: landscape, width: tile) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private func tileView(_ key: String, landscape: Bool, width: CGFloat) -> some View {
        let on = (landscape ? flow.pickedLandscapes : flow.picks).contains(key)
        return PileCard(pile: Pile(card: key), marks: on ? ["✓"] : [], width: width, wide: landscape) {
            flow.togglePick(key, landscape: landscape)
        }
        .modifier(ZoomSource(key: key))
        .opacity(on ? 1 : 0.8)
        .shadow(color: on ? Theme.gold : .clear, radius: 8)
        .scaleEffect(on ? 1.04 : 1)
        .animation(.spring(duration: 0.25), value: on)
        .overlay(alignment: .topTrailing) {
            Button { open(key) } label: {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.ink, Theme.paper)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(x: 14, y: -14)
            .accessibilityLabel(Text(verbatim: "Info"))
        }
        .accessibilityAddTraits(on ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: on)
    }

    private func matches(_ key: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty, let card = model.data.cards[key] else { return true }
        return card.n.contains { $0?.localizedCaseInsensitiveContains(q) ?? false }
    }

    /// By cost, then name (web `costKey`, then `nm`).
    private func sorted(_ keys: [String]) -> [String] {
        keys.sorted {
            let a = model.data.cards[$0]?.costKey ?? 0, b = model.data.cards[$1]?.costKey ?? 0
            return a != b ? a < b : model.cardName($0) < model.cardName($1)
        }
    }
}

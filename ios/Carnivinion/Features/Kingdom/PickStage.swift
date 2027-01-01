import SwiftUI

/// Step 3 of "Selbst wählen": pick ten kingdom cards and any landscapes from the chosen boxes (web `renderPick`).
/// A tap picks a card, a sideways slide several as in Photos, a hold opens the card (owner 2026-12-23).
struct PickStage: View {
    @Environment(AppModel.self) private var model
    let flow: DrawFlow
    let width: CGFloat
    let open: (String) -> Void
    @State private var query = ""
    @State private var holds = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A picked card's name flies from the card into the row at the top.
    @Namespace private var flight
    /// The names in the row: still during a slide, a new row there would push the cards away under the finger.
    private var named: [String] { flow.sliding?.picks ?? flow.picks }
    private var flying: Animation? { reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.15) }
    private let gap = CGSize(width: 14, height: Theme.Space.l)

    var body: some View {
        let sections = self.sections
        VStack(spacing: Theme.Space.m) {
            StageTitle(title: t("q3m"), lead: "\(flow.picks.count) / 10 \(t("q3ml"))")
            FlowRow(items: named) { key in
                Button("\(model.cardName(key)) ✕") { toggle(key, landscape: false) }
                    .buttonStyle(StallButtonStyle())
                    .matchedGeometryEffect(id: key, in: flight, properties: .position)
                    .transition(reduceMotion ? .identity : ArcPath.flight)
            }
            .zIndex(1)   // over the cards while it flies
            TextField(t("searchCards"), text: $query)
                .fairField()
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            ForEach(sections, id: \.box) { section in
                grid(section.cards, first: section.first) {
                    if let box = section.box {
                        Emblem(box: box, size: 30)
                        Text(model.boxName(box))
                    } else {
                        Text(t("landsOpt"))
                    }
                }
            }
        }
        .backgroundPreferenceValue(PickGrid.Key.self) { grids in
            GeometryReader { geo in slideArea(sections.flatMap(\.cards), grids: grids, geo: geo) }
        }
        .onChange(of: query) { flow.endSlide() }   // other cards now: the slide's numbers no longer fit
        .onDisappear {
            flow.endSlide()
            PileMenu.held = false
        }
        .sensoryFeedback(.impact, trigger: holds)
        .scrollDismissesKeyboard(.interactively)
    }

    /// The cards of a box, or the landscapes (no box), and the number of its first card in the whole picker.
    private struct Section {
        let box: String?
        let cards: [PickCard]
        let first: Int
    }

    private var sections: [Section] {
        let pool = flow.pickPool
        let engine = model.engine()
        var sections: [Section] = []
        func add(_ box: String?, _ keys: [String]) {
            guard !keys.isEmpty else { return }
            let first = sections.last.map { $0.first + $0.cards.count } ?? 0
            sections.append(Section(box: box, cards: keys.map { PickCard(key: $0, landscape: box == nil) }, first: first))
        }
        for box in flow.boxes ?? [] {
            let inBox = Set(engine.boxCards(box))
            add(box, sorted(pool.kingdom.filter { inBox.contains($0) && matches($0) }))
        }
        add(nil, pool.landscapes.filter(matches).sorted { model.cardName($0) < model.cardName($1) })
        return sections
    }

    private func slideArea(_ cards: [PickCard], grids: [(PickGrid, Anchor<CGRect>)], geo: GeometryProxy) -> some View {
        SlideSelect(hit: { point in
            grids.lazy.compactMap { $0.0.card(at: point, in: geo[$0.1], gap: gap) }.first
        }, start: { index in
            PileMenu.held = true   // the finger's release on a card is no tap
            flow.startSlide(over: cards, at: index)
        }, move: { flow.slide(to: $0) }, end: {
            withAnimation(flying) { flow.endSlide() }
            DispatchQueue.main.async { PileMenu.held = false }
        })
    }

    private func grid(_ cards: [PickCard], first: Int, @ViewBuilder title: () -> some View) -> some View {
        let columns = cards[0].landscape ? 2 : 3
        let tile = (width - gap.width * CGFloat(columns - 1)) / CGFloat(columns) - 6
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                title()
                Text("\(cards.count)").foregroundStyle(Theme.muted)
            }
            .font(.fair(20))
            .foregroundStyle(Theme.text)
            .halo()
            .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap.width), count: columns), spacing: gap.height) {
                ForEach(cards, id: \.self) { card in tileView(card.key, landscape: card.landscape, width: tile) }
            }
            .anchorPreference(key: PickGrid.Key.self, value: .bounds) {
                [(PickGrid(first: first, count: cards.count, columns: columns), $0)]
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private func toggle(_ key: String, landscape: Bool) {
        withAnimation(flying) { flow.togglePick(key, landscape: landscape) }
    }

    private func tileView(_ key: String, landscape: Bool, width: CGFloat) -> some View {
        let on = (landscape ? flow.pickedLandscapes : flow.picks).contains(key)
        return PileCard(pile: Pile(card: key), picked: on, width: width, wide: landscape) {
            toggle(key, landscape: landscape)
        }
        .overlay(alignment: .bottomTrailing) {
            TickRing(on: on, size: 26)
                .background(Circle().fill(Theme.paper))
                .opacity(on ? 1 : 0)
                .offset(x: 7, y: 7)
                .allowsHitTesting(false)
        }
        .background {
            // where the name takes off: gone once it is in the row
            if !reduceMotion, !landscape, !named.contains(key) { Color.clear.matchedGeometryEffect(id: key, in: flight) }
        }
        .modifier(ZoomSource(key: key))
        .opacity(on ? 1 : 0.8)
        .shadow(color: on ? Theme.gold : .clear, radius: 8)
        .scaleEffect(on ? 1.04 : 1)
        .animation(.spring(duration: 0.25), value: on)
        .geometryGroup()   // only the pick itself: the card moves down with the others when the row above grows
        // simultaneous, so a slow drag still scrolls, as on the table; the tap skips the release after it
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
            guard !PileMenu.held else { return }
            PileMenu.held = true
            holds += 1
            open(key)
        })
        .accessibilityAction(named: t("open")) { open(key) }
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

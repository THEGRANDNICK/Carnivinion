import SwiftUI

/// "Describe a game" (web `wishSheet`): the wish in the players' own words, then how many and which boxes,
/// then the ten cards found, with what each one does and which go well together.
struct WishSheet: View {
    enum Step: Int { case text, boxes, result }

    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(\.dismiss) private var dismiss
    /// Kept by the page behind, so a sheet closed by accident does not lose the wish.
    @Binding var text: String
    let play: (WishResult) -> Void
    @State private var step = Step.text
    /// The page asked for; `step` follows once the page that leaves knows the direction too.
    @State private var target = Step.text
    /// On to the next step, or back: the pages slide that way.
    @State private var forward = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var missed = false
    /// Counts the wishes nothing was understood of: the field shakes.
    @State private var misses = 0
    @State private var wish = Wish()
    @State private var count: Int?
    @State private var boxes: [String] = []
    @State private var found: WishResult?
    @State private var shown: CardKey?
    @FocusState private var typing: Bool

    var body: some View {
        ParchmentSheet(title: t(step == .result ? "wishFound" : "wishT")) {
            ZStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    switch step {
                    case .text: question
                    case .boxes: choice
                    case .result: if let found { result(found) }
                    }
                }
                .geometryGroup()   // the page slides as one: a button just let go does not trail behind
                .id(step)
                .transition(reduceMotion ? .opacity : .push(from: forward ? .trailing : .leading))
            }
            .animation(.smooth(duration: 0.3), value: step)   // only the pages: the title changes at once
            .onChange(of: target) { step = target }
        }
        .sheet(item: $shown) { CardPager(start: $0.id, keys: $0.all).environment(model).environment(assets) }
        .overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
    }

    private func go(_ next: Step) {
        forward = next.rawValue > step.rawValue
        target = next
    }

    // MARK: the wish

    @ViewBuilder private var question: some View {
        TextField(t("wishBar"), text: $text, prompt: Text(t("wishPh")), axis: .vertical)
            .lineLimit(3...8)
            .fairField()
            .focused($typing)
            .onAppear { typing = true }
            .accessibilityIdentifier("wishText")
            .shakes(misses)
        if missed { Text(t("wishNone")).font(.text(15)).foregroundStyle(Theme.redText) }
        WrapLayout(spacing: 8, leading: true) {
            ForEach(t("wishEx").components(separatedBy: "|"), id: \.self) { word in
                chip(word) { text = text.isEmpty ? word : text + ", " + word }
            }
        }
        buttons { Button(t("wishNext")) { read() }.buttonStyle(StallButtonStyle(current: true)).accessibilityIdentifier("wishNext") }
    }

    private func read() {
        wish = model.engine().readWish(text)
        // the chips and the button make room together
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { missed = wish.isEmpty }
        guard !missed else {
            misses += 1
            return AccessibilityNotification.Announcement(t("wishNone")).post()
        }
        (count, boxes) = (wish.count, wish.boxes)
        typing = false
        go(.boxes)
    }

    // MARK: the boxes

    @ViewBuilder private var choice: some View {
        if !(wish.order + wish.cards + wish.not + wish.out).isEmpty {
            heading("wishGot")
            WrapLayout(spacing: 8, leading: true) {
                ForEach(wish.order, id: \.self) { label in
                    let much = wish.want[label] ?? .some
                    gone(t("wl_" + label) + (much == .some ? "" : ": " + t("wm_" + much.rawValue))) { wish.drop(label) }
                }
                ForEach(wish.cards, id: \.self) { card in
                    gone(model.cardName(card)) { wish.cards.removeAll { $0 == card } }
                }
                ForEach(wish.not, id: \.self) { card in
                    gone("\(model.cardName(card)): \(t("wm_none"))") { wish.not.removeAll { $0 == card } }
                }
                ForEach(wish.out, id: \.self) { box in
                    gone("\(model.boxName(box)): \(t("wm_none"))") { wish.out.removeAll { $0 == box } }
                }
            }
        }
        if !wish.missing.isEmpty {
            Text(t("wishMiss", ["n": wish.missing.map(model.cardName).joined(separator: ", ")]))
                .font(.text(15)).foregroundStyle(Theme.muted)
        }
        heading("wishN")
        WrapLayout(spacing: 8, leading: true) {
            chip(t("wishAny"), on: count == nil) { count = nil }
            ForEach(1...max(1, min(6, model.playableBoxes.count)), id: \.self) { n in chip("\(n)", on: count == n) { count = n } }
        }
        heading("wishPref")
        WrapLayout(spacing: 8, leading: true) {
            ForEach(model.playableBoxes, id: \.self) { box in
                chip(model.boxName(box), on: boxes.contains(box)) {
                    wish.out.removeAll { $0 == box }
                    if boxes.contains(box) { boxes.removeAll { $0 == box } } else { boxes.append(box) }
                }
            }
        }
        buttons {
            Button("‹ " + t("wishT")) { go(.text) }.buttonStyle(StallButtonStyle())
            Button(t("wishFind")) { find() }.buttonStyle(StallButtonStyle(current: true)).accessibilityIdentifier("wishFind")
        }
    }

    private func find() {
        var engine = model.engine()
        guard let result = engine.find(wish, count: count, prefer: boxes) else {
            model.warn(t("notEnough"))
            return
        }
        found = result
        go(.result)
        FairAudio.shared.play(.card)
    }

    // MARK: the cards

    @ViewBuilder private func result(_ found: WishResult) -> some View {
        let engine = model.engine(), cards = engine.byCost(found.cards, name: model.cardName)
        Text(found.boxes.map(model.boxName).joined(separator: " · ")).font(.text(15)).foregroundStyle(Theme.muted)
        VStack(spacing: 0) {
            ForEach(cards, id: \.self) { card in
                Button { shown = CardKey(id: card, all: cards) } label: { CatalogRow(key: card, detail: does(card, found)) }
                    .buttonStyle(.plain)
            }
        }
        heading("wishWhy")
        ForEach(engine.wishPairs(found).prefix(4)) { pair in
            Text("• " + t(pair.key, ["a": model.cardName(pair.a), "b": model.cardName(pair.b)])).font(.text(16))
        }
        buttons {
            Button("‹ " + t("st2")) { go(.boxes) }.buttonStyle(StallButtonStyle())
            Button(t("wishAgain")) { find() }.buttonStyle(StallButtonStyle())
            Button(t("playThis")) {
                dismiss()
                play(found)
            }
            .buttonStyle(StallButtonStyle(current: true)).accessibilityIdentifier("wishPlay")
        }
    }

    /// What a card brings, the wished things first.
    private func does(_ card: String, _ found: WishResult) -> String {
        let labels = (found.labels[card] ?? []).filter { !["easy", "hard"].contains($0) || wish.want[$0] != nil }.sorted()
        return (labels.filter { wish.want[$0] != nil } + labels.filter { wish.want[$0] == nil }).prefix(4)
            .map { t("wl_" + $0) }.joined(separator: " · ")
    }

    // MARK: parts

    private func heading(_ key: String) -> some View {
        Text(t(key)).font(.text(17, relativeTo: .headline).weight(.bold)).accessibilityAddTraits(.isHeader)
            .padding(.top, Theme.Space.m)
    }

    private func chip(_ title: String, on: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button { FairAudio.shared.play(.tap); action() } label: {
            Text(title).woodChip(on: on).frame(minWidth: 40, minHeight: 40).contentShape(Rectangle())   // room for the finger
        }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// A part of the wish: a tap takes it out.
    private func gone(_ title: String, _ action: @escaping () -> Void) -> some View {
        chip(title + " ✕", on: true, action).accessibilityLabel(t("del") + ": " + title)
    }

    private func buttons(@ViewBuilder _ content: () -> some View) -> some View {
        WrapLayout(spacing: Theme.Space.s) { content() }.frame(maxWidth: .infinity)
            .geometryGroup()   // a button just let go moves with the page, not in its own time
            .padding(.top, Theme.Space.s)
    }
}

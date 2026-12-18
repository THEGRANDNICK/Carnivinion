import SwiftUI

/// The small button on a result row that counts the player's points for this game's kingdom.
struct ScorePadButton: View {
    @Environment(AppModel.self) private var model
    let gameID: UUID
    let player: String
    let apply: (Int) -> Void
    @State private var open = false

    var body: some View {
        if let kingdom = model.history.first(where: { $0.id == gameID })?.kingdom {
            Button { open = true } label: {
                Image(systemName: "plus.forwardslash.minus").accessibilityHidden(true)
            }
            .buttonStyle(StallButtonStyle())
            .accessibilityLabel("\(t("scorePad")) \(player)")
            .accessibilityIdentifier("scorePad-\(player)")
            .sheet(isPresented: $open) { ScorePadSheet(kingdom: kingdom, player: player, apply: apply).environment(model) }
        }
    }
}

/// "Count points": one stepper per thing this kingdom scores, the total, and "Apply" into the points field.
struct ScorePadSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let kingdom: Kingdom
    let player: String
    let apply: (Int) -> Void
    @State private var counts: [ScorePad.Input: Int] = [:]

    var body: some View {
        let total = ScorePad.total(counts, kingdom: kingdom)
        ParchmentSheet(title: "\(t("scorePad")) · \(player)") {
            Panel {
                ForEach(ScorePad.inputs(for: kingdom), id: \.self) { input in
                    StepperRow(title: label(input), value: Binding(get: { counts[input] ?? 0 }, set: { counts[input] = $0 }),
                               range: 0...999)
                }
            }
            Text(t("scoreNotCounted")).font(.text(14)).foregroundStyle(Theme.muted)
            HStack {
                Text("\(total) \(t("ptsShort"))").font(.fair(24)).contentTransition(.numericText())
                Spacer()
                Button(t("apply")) { apply(total); dismiss() }.buttonStyle(StallButtonStyle(current: true))
            }
        }
    }

    private func label(_ input: ScorePad.Input) -> String {
        switch input {
        case .card(let key): return model.cardName(key)
        case .cardsTotal: return t("cardsTotal")
        case .actionCards: return t("actionCards")
        case .silvers: return model.cardName("Silver")
        case .golds: return model.cardName("Gold")
        case .differentCards: return t("differentCards")
        case .vpTokens: return t("mat.vp")
        }
    }
}

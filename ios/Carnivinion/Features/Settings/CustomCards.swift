import SwiftUI

/// A row to add an own card and the own cards under it (web settings `customT`); they are dealt as the box "My cards".
struct CustomCardRows: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var editing: CustomCard?

    var body: some View {
        VStack(spacing: 0) {
            PanelRow(title: t("customT")) {
                Button("＋ " + t("newCard")) { editing = CustomCard(id: "", n: "", c: "3", t: ["Action"], d: "") }
                    .buttonStyle(StallButtonStyle())
            }
            ForEach(model.settings.custom) { card in
                PanelRow(title: card.n, hint: card.t.map(model.typeName).joined(separator: " – ") + " · " + card.c, emblem: "custom") {
                    Button(t("editCard")) { editing = card }.buttonStyle(StallButtonStyle())
                }
            }
        }
        .sheet(item: $editing) { CustomCardSheet(card: $0).environment(model).environment(assets) }
    }
}

/// Name, cost, types and text of an own card; saved, it opens as a card to add a picture (web `customSheet`).
struct CustomCardSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var card: CustomCard
    @State private var saved: CardKey?

    var body: some View {
        let name = card.n.trimmingCharacters(in: .whitespacesAndNewlines)
        ParchmentSheet(title: card.id.isEmpty ? t("newCard") : t("editCard")) {
            field(t("cardName")) { TextField("", text: $card.n).fairField() }
            field(t("cardCost")) { TextField("", text: $card.c).keyboardType(.numberPad).fairField().frame(maxWidth: 110) }
            field(t("cardTypes")) {
                WrapLayout(spacing: 8, lineSpacing: 8, leading: true) {
                    ForEach(CustomCard.types, id: \.self) { type in
                        let on = card.t.contains(type)
                        Button(model.typeName(type)) {
                            if on { card.t.removeAll { $0 == type } } else { card.t.append(type) }
                        }
                        .woodChip(on: on)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            field(t("cardText")) { TextField("", text: $card.d, axis: .vertical).lineLimit(4...10).fairField() }
            Text(t("customHint")).font(.text(14.5)).foregroundStyle(Theme.muted)
            GeneratorLink()
            let buttons = typeSize.row(spacing: 8)
            buttons {
                Button(t("saveCard")) { save(name) }
                    .buttonStyle(StallButtonStyle(current: true))
                    .disabled(name.isEmpty)
                    .opacity(name.isEmpty ? 0.5 : 1)
                if !card.id.isEmpty {
                    Button(t("deleteCard")) {
                        model.deleteCustom(card.id)
                        assets.remove(card.key)
                        dismiss()
                    }
                    .buttonStyle(StallButtonStyle(danger: true))
                }
            }
        }
        .sheet(item: $saved, onDismiss: { dismiss() }, content: {
            CardPager(start: $0.id, keys: []).environment(model).environment(assets)
        })
    }

    private func field(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text(title).font(.text(15).weight(.semibold))
            content()
        }
    }

    /// Like the web's `savecustom`: at most 40 letters, cost 0 when empty, an Action when no type is chosen.
    private func save(_ name: String) {
        let saved = CustomCard(id: card.id.isEmpty ? CustomCard.newID() : card.id, n: String(name.prefix(40)),
                               c: card.c.trimmingCharacters(in: .whitespaces).isEmpty ? "0" : card.c.trimmingCharacters(in: .whitespaces),
                               t: card.t.isEmpty ? ["Action"] : card.t, d: card.d.trimmingCharacters(in: .whitespacesAndNewlines))
        model.saveCustom(saved)
        self.saved = CardKey(id: saved.key)
    }
}

/// The web's link to the Dominion card generator, for a printed own card.
private struct GeneratorLink: View {
    var body: some View {
        if let url = URL(string: "https://shardofhonor.github.io/dominion-card-generator/") {
            Link(t("generator"), destination: url).font(.text(15).weight(.semibold)).foregroundStyle(Theme.redText)
                .multilineTextAlignment(.leading)
        }
    }
}

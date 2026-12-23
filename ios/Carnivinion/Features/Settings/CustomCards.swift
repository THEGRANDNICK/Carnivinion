import SwiftUI
import UniformTypeIdentifiers

/// A row to add an own card and the own cards under it (web settings `customT`); each is dealt with its box.
struct CustomCardRows: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var adding = false
    /// Chosen in the "New card" sheet, edited once that sheet is gone.
    @State private var next: Drafts?
    @State private var editing: Drafts?

    private struct Drafts: Identifiable {
        let id = UUID()
        let all: [CardDraft]
    }

    var body: some View {
        VStack(spacing: 0) {
            PanelRow(title: t("customT")) {
                Button("＋ " + t("newCard")) { adding = true }
                    .buttonStyle(StallButtonStyle())
                    .accessibilityIdentifier("newCard")
            }
            ForEach(model.settings.custom) { card in
                PanelRow(title: card.n, hint: [card.t.map(model.typeName).joined(separator: " – "), card.c, model.boxName(card.boxID)]
                    .joined(separator: " · "), emblem: card.boxID) {
                    Button(t("editCard")) { editing = Drafts(all: [CardDraft(card: card)]) }.buttonStyle(StallButtonStyle())
                }
            }
        }
        .sheet(isPresented: $adding, onDismiss: {
            editing = next
            next = nil
        }, content: {
            NewCardSheet { drafts in
                next = Drafts(all: drafts)
                adding = false
            }
            .environment(model)
        })
        .sheet(item: $editing) { CustomCardSheet(drafts: $0.all).environment(model).environment(assets) }
    }
}

/// Where a new card comes from: made here, or designed in one of the two generators and brought in as files (web `newCardSheet`).
struct NewCardSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let start: ([CardDraft]) -> Void
    @State private var importing = false
    @State private var empty = false

    var body: some View {
        ParchmentSheet(title: t("newCard")) {
            Button(t("makeHere")) { start([CardDraft(card: CustomCard(id: "", n: "", c: "3", t: ["Action"], d: ""))]) }
                .buttonStyle(StallButtonStyle(current: true))
                .accessibilityIdentifier("makeHere")
            part("genT", "genHint")
            let buttons = typeSize.row(spacing: Theme.Space.s)
            buttons {
                generator("genOld", "https://shardofhonor.github.io/dominion-card-generator/")
                generator("genNew", "https://dominion-generator.pages.dev/")
            }
            part("importCardsT", "importCardsHint")
            Button(t("importCards")) { importing = true }.buttonStyle(StallButtonStyle())
            if empty { Text(t("noCards")).font(.text(14.5)).foregroundStyle(Theme.redText) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image, .json, .zip], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            let own = model.settings.custom, types = model.data.types, points = t("vpShort")
            Task {
                // off the main thread: a large .zip, or a file iCloud loads first
                let drafts = await Task.detached {
                    CardImport.drafts(urls.flatMap(Self.files), own: own, types: types, points: points)
                }.value
                empty = drafts.isEmpty
                if !empty { start(drafts) }
            }
        }
    }

    @ViewBuilder private func part(_ title: String, _ hint: String) -> some View {
        Text(t(title)).font(.card(18)).padding(.top, Theme.Space.m).accessibilityAddTraits(.isHeader)
        Text(t(hint)).font(.text(14.5)).foregroundStyle(Theme.muted)
    }

    @ViewBuilder private func generator(_ name: String, _ address: String) -> some View {
        if let url = URL(string: address) { Link(t(name), destination: url).buttonStyle(StallButtonStyle()) }
    }

    /// A picked file, or what is in a picked .zip; read only when needed, so a set of large pictures does not fill the memory.
    nonisolated private static func files(_ url: URL) -> [CardImport.File] {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return [] }
        guard url.pathExtension.lowercased() == "zip" else { return [(name: url.lastPathComponent, read: { data })] }
        guard let zip = ZipReader(data: data) else { return [] }
        return zip.entries.filter { !$0.name.hasSuffix("/") && !$0.name.contains("__MACOSX") }
            .map { entry in (name: entry.name, read: { zip.contents(of: entry) }) }
    }
}

/// Name, box, cost, types and text of an own card, several one after another; the last one saved opens as a card,
/// to look at it or add a picture (web `customSheet`).
struct CustomCardSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let drafts: [CardDraft]
    @State private var index = 0
    @State private var card: CustomCard
    /// The name of a new box while one is typed.
    @State private var newBox: String?
    @State private var saving = false
    @State private var saved: CardKey?

    init(drafts: [CardDraft]) {
        self.drafts = drafts
        _card = State(initialValue: drafts[0].card)
    }

    var body: some View {
        let name = Self.trim(card.n)
        let ready = !name.isEmpty && newBox.map(Self.trim) != "" && !saving
        ParchmentSheet(title: t(card.id.isEmpty ? "newCard" : "editCard") + (drafts.count > 1 ? " \(index + 1) / \(drafts.count)" : "")) {
            field(t("cardName")) { TextField("", text: $card.n).fairField().accessibilityLabel(t("cardName")) }
            field(t("cardBox")) { boxes }
            field(t("cardCost")) { TextField("", text: $card.c).keyboardType(.numberPad).fairField().frame(maxWidth: 110) }
            field(t("cardTypes")) {
                chips {
                    // an imported card can have a type of its own
                    ForEach(CustomCard.types + card.t.filter { !CustomCard.types.contains($0) }, id: \.self) { type in
                        chip(model.typeName(type), on: card.t.contains(type)) {
                            if card.t.contains(type) { card.t.removeAll { $0 == type } } else { card.t.append(type) }
                        }
                    }
                }
            }
            field(t("cardText")) { TextField("", text: $card.d, axis: .vertical).lineLimit(4...10).fairField() }
            Text(t("customHint")).font(.text(14.5)).foregroundStyle(Theme.muted)
            let buttons = typeSize.row(spacing: 8)
            buttons {
                Button(t("saveCard")) { save(name) }
                    .buttonStyle(StallButtonStyle(current: true))
                    .disabled(!ready)
                    .opacity(ready ? 1 : 0.5)
                if !card.id.isEmpty && drafts.count == 1 {   // deleting would end the row of imported cards
                    Button(t("deleteCard")) {
                        model.deleteCustom(card.id)
                        assets.remove(card.key)
                        dismiss()
                    }
                    .buttonStyle(StallButtonStyle(danger: true))
                }
            }
        }
        .id(index)   // the next card starts at the top
        .sheet(item: $saved, onDismiss: { dismiss() }, content: {
            CardPager(start: $0.id, keys: []).environment(model).environment(assets)
        })
    }

    /// "My cards", the own boxes, the fan cards, or a new box with its name.
    @ViewBuilder private var boxes: some View {
        let own = (model.settings.custom + [card]).compactMap(\.b).filter { $0 != "fan" }
            .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        chips {
            boxChip(t("customBox"), nil)
            ForEach(own, id: \.self) { boxChip($0, $0) }
            boxChip(model.boxName("fan"), "fan")
            chip("＋ " + t("newBox"), on: newBox != nil) { newBox = newBox ?? "" }
        }
        if newBox != nil {
            TextField(t("boxNameL"), text: Binding(get: { newBox ?? "" }, set: { newBox = String($0.prefix(30)) })).fairField()
        }
    }

    private func boxChip(_ title: String, _ box: String?) -> some View {
        chip(title, on: newBox == nil && card.b == box) {
            card.b = box
            newBox = nil
        }
    }

    private func chip(_ title: String, on: Bool, tap: @escaping () -> Void) -> some View {
        Button(title, action: tap).woodChip(on: on).accessibilityAddTraits(on ? .isSelected : [])
    }

    private func chips(@ViewBuilder content: () -> some View) -> some View {
        WrapLayout(spacing: 8, lineSpacing: 8, leading: true) { content() }
    }

    private func field(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text(title).font(.text(15).weight(.semibold))
            content()
        }
    }

    private static func trim(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Like the web's `saveDraft`: at most 40 letters, cost 0 when empty, an Action when no type is chosen; then the next card.
    private func save(_ name: String) {
        let cost = Self.trim(card.c)
        let done = CustomCard(id: card.id.isEmpty ? CustomCard.newID() : card.id, n: String(name.prefix(40)), c: cost.isEmpty ? "0" : cost,
                              t: card.t.isEmpty ? ["Action"] : card.t, d: Self.trim(card.d),
                              b: newBox.map { model.box(named: Self.trim($0)) } ?? card.b)
        model.saveCustom(done)
        saving = true
        Task {
            if let picture = drafts[index].picture {
                let data = await Task.detached { picture() }.value
                var stored = false
                if let data { stored = await assets.putPicture(data, for: done.key) }
                if !stored { model.toast = t("noPhotoStore") }
            }
            saving = false
            guard index + 1 < drafts.count else {
                saved = CardKey(id: done.key)
                return
            }
            index += 1
            card = drafts[index].card
            if card.id.isEmpty { card.b = done.b }   // a set goes into one box
            newBox = nil
        }
    }
}

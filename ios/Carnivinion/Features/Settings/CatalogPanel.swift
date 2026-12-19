import SwiftUI

/// Optionen › Karten: the card catalog, the players' own cards and the rulebooks' kingdoms (web settings `cardsCatT`,
/// `customT`, `officialT`).
struct CatalogPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var catalog = false
    @State private var official = false

    var body: some View {
        GroupTitle(title: t("cardsCatT"), small: true, first: true)
        Panel {
            PanelRow(title: t("searchCards")) {
                Button(t("openCatalog")) { catalog = true }.buttonStyle(StallButtonStyle())
            }
        }
        .sheet(isPresented: $catalog) { CatalogSheet().environment(model).environment(assets) }
        CustomCardsPanel()
        GroupTitle(title: t("officialT"), small: true)
        Panel {
            PanelRow(title: "", hint: t("officialHint")) {
                Button(t("openOfficial")) { official = true }.buttonStyle(StallButtonStyle())
            }
        }
        .sheet(isPresented: $official) { OfficialSheet().environment(model).environment(assets) }
    }
}

/// Every card, searchable, by owned boxes, all or one box, in kingdom cards, landscapes and non-supply (web `renderCards`).
struct CatalogSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var query = ""
    @State private var filter = "owned"
    @State private var shown: CardKey?
    /// Sorted once per filter and search, not on every redraw: "Alle" is about a thousand cards (#79).
    @State private var cached: (key: String, sections: CatalogSections)?

    var body: some View {
        let key = filter + "|" + query
        let sections = cached?.key == key ? cached!.sections : model.engine().catalog(filter, query: query, name: model.cardName)
        ParchmentSheet(title: t("cardsCatT")) {
            SearchField(query: $query)
            WoodSegment(selection: $filter, options: [("owned", t("owned")), ("all", t("all"))])
            boxChips
            if model.data.boxes.contains(where: { $0.id == filter }) {
                Text(model.boxName(filter)).font(.fair(22)).accessibilityAddTraits(.isHeader)
            }
            part(t("kingdomCards"), sections.kingdom, all: sections.all)
            part(t("landscapes"), sections.landscapes, all: sections.all)
            part(t("nonSupply"), sections.nonSupply, all: sections.all)
            if sections.all.isEmpty { Text(verbatim: "—").frame(maxWidth: .infinity).foregroundStyle(Theme.muted) }
        }
        .sheet(item: $shown) { CardPager(start: $0.id, keys: $0.all).environment(model).environment(assets) }
        .onChange(of: key, initial: true) { cached = (key, model.engine().catalog(filter, query: query, name: model.cardName)) }
    }

    /// One emblem per box to show only its cards (web `.emchip`).
    private var boxChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Space.s) {
                ForEach(model.data.boxes) { box in
                    let on = filter == box.id
                    Button { filter = box.id } label: {
                        Emblem(box: box.id, size: 36)
                            .padding(3)
                            .overlay(Circle().strokeBorder(on ? Theme.red : .clear, lineWidth: 2.5))
                            .opacity(on ? 1 : 0.75)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Lang.pick(box.n))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    @ViewBuilder private func part(_ title: String, _ keys: [String], all: [String]) -> some View {
        if !keys.isEmpty {
            (Text(title + " ") + Text("\(keys.count)").font(.text(15)).foregroundStyle(Theme.muted))
                .font(.fair(20))
                .padding(.top, Theme.Space.s)
                .accessibilityAddTraits(.isHeader)
            LazyVStack(spacing: 0) {
                ForEach(keys, id: \.self) { key in
                    Button { shown = CardKey(id: key, all: all) } label: { CatalogRow(key: key) }
                        .buttonStyle(.plain)
                }
            }
        }
    }
}

/// The cards that can take a card's place on the table, to choose one (web `pickerSheet`).
struct ReplacePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let key: String
    let choose: (String) -> Void
    @State private var query = ""

    var body: some View {
        let choices = model.currentGame.map { model.engine().choices(replacing: key, in: $0.kingdom, name: model.cardName) } ?? []
        let q = query.trimmingCharacters(in: .whitespaces)
        ParchmentSheet(title: t("replaceWith")) {
            Text(model.cardName(key)).font(.text(15)).foregroundStyle(Theme.muted)
            SearchField(query: $query)
            LazyVStack(spacing: 0) {
                ForEach(choices.filter { q.isEmpty || model.cardName($0).localizedCaseInsensitiveContains(q) }, id: \.self) { card in
                    Button {
                        choose(card)
                        dismiss()
                    } label: { CatalogRow(key: card) }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// The search line of the catalog and the picker.
private struct SearchField: View {
    @Binding var query: String

    var body: some View {
        TextField(t("searchCards"), text: $query)
            .fairField()
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .submitLabel(.search)
    }
}

/// A card in a list: cost, name and its box's emblem (web `.pickrow`).
struct CatalogRow: View {
    @Environment(AppModel.self) private var model
    let key: String

    var body: some View {
        HStack(spacing: 12) {
            if let card = model.data.cards[key] { CostBadge(card: card) }
            Text(model.cardName(key)).font(.text(16).weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
            if let box = model.boxOf(key) { Emblem(box: box, size: 28) }
        }
        .foregroundStyle(Theme.text)
        .padding(.vertical, 8)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { DashedLine() }
    }
}

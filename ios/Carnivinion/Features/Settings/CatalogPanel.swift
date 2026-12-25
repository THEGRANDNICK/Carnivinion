import SwiftUI

/// Optionen › Karten, all in one box: the card catalog, the rulebooks' kingdoms, the players' own cards, the blocked cards
/// and the rulebooks (web settings `catCards`).
struct CatalogPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var catalog = false
    @State private var official = false

    var body: some View {
        GroupTitle(title: t("catCards"), small: true, first: true)
        Panel {
            LinkRow(title: t("cardsCatT")) { catalog = true }
                .accessibilityIdentifier("openCatalog")
                .sheet(isPresented: $catalog) { CatalogSheet().environment(model).environment(assets) }
            LinkRow(title: t("officialT")) { official = true }
                .sheet(isPresented: $official) { OfficialSheet().environment(model).environment(assets) }
            CustomCardRows()
            blocked
            RulebookRows()
        }
    }

    private var blocked: some View {
        let cards = model.settings.blocked
        return FoldRow(title: t("blocked"), count: "\(cards.count)") {} content: {
            if cards.isEmpty { PanelRow(title: "", hint: t("noneBlocked")) { EmptyView() } }
            ForEach(cards, id: \.self) { card in
                PanelRow(title: model.cardName(card), emblem: model.boxOf(card)) {
                    Button(t("unblock")) { model.toggleBlock(card) }.buttonStyle(StallButtonStyle())
                }
            }
        }
    }
}

/// Every card, searchable, by owned boxes, all or one box, in kingdom cards, landscapes and non-supply (web `renderCards`).
struct CatalogSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var query = ""
    @State private var filter = "owned"
    @State private var shown: CardKey?
    @Namespace private var zoom
    /// Sorted once per filter and search, not on every redraw: "Alle" is about a thousand cards (#79).
    @State private var cached: (key: String, sections: CatalogSections)?

    var body: some View {
        @Bindable var model = model
        let key = filter + "|" + query
        let sections = cached?.key == key ? cached!.sections : CatalogSections()   // sorted in onChange, once
        ParchmentSheet(title: t("cardsCatT")) {
            SearchField(query: $query)
            WrapLayout(spacing: Theme.Space.m, leading: true) {   // side by side; under each other at large text sizes
                WoodSegment(selection: $filter, options: [("owned", t("owned")), ("all", t("all"))])
                WoodSegment(selection: $model.settings.catalogPictures, options: [(false, t("vList")), (true, t("vPics"))])
            }
            boxChips
            if model.data.boxes.contains(where: { $0.id == filter }) {
                Text(model.boxName(filter)).font(.fair(22)).accessibilityAddTraits(.isHeader)
            }
            part(t("kingdomCards"), sections.kingdom, all: sections.all)
            part(t("landscapes"), sections.landscapes, all: sections.all)
            part(t("nonSupply"), sections.nonSupply, all: sections.all)
            if sections.all.isEmpty { Text(verbatim: "—").frame(maxWidth: .infinity).foregroundStyle(Theme.muted) }
        }
        .environment(\.cardZoom, zoom)
        .sheet(item: $shown) { CardPager(start: $0.id, keys: $0.all, zoom: zoom).environment(model).environment(assets) }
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
            if model.settings.catalogPictures {
                grid(keys.filter { !isWide($0) }, all: all, wide: false)
                grid(keys.filter(isWide), all: all, wide: true)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(keys, id: \.self) { key in
                        Button { shown = CardKey(id: key, all: all) } label: { CatalogRow(key: key) }
                            .buttonStyle(.plain)
                            .modifier(ZoomSource(key: key))
                    }
                }
            }
        }
    }

    /// Landscapes, and the Hexes, States and Artifacts of the non-supply, are printed sideways.
    private func isWide(_ key: String) -> Bool {
        guard let card = model.data.cards[key] else { return false }
        return !["K", "X"].contains(card.k) || card.t.contains { ["Hex", "State", "Artifact"].contains($0) }
    }

    @ViewBuilder private func grid(_ keys: [String], all: [String], wide: Bool) -> some View {
        if !keys.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: wide ? 150 : 100), spacing: Theme.Space.s)], spacing: Theme.Space.s) {
                ForEach(keys, id: \.self) { key in
                    Button { shown = CardKey(id: key, all: all) } label: { CatalogPicture(key: key, wide: wide) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(model.cardName(key))
                        .modifier(ZoomSource(key: key))
                }
            }
        }
    }
}

/// A card in the catalog's grid: its whole picture, or a pile's first one; its name, cost and box while there is none.
private struct CatalogPicture: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    let key: String
    let wide: Bool
    @State private var image: UIImage?

    var body: some View {
        let has = { (key: String) in assets.keys.contains(key) }
        let photo = has(key) ? key : model.data.pileMembers(key).first(where: has)
        Color.clear
            .aspectRatio(wide ? 1.6 : 1 / 1.6, contentMode: .fit)
            .overlay {
                if let picture = photo.flatMap({ image ?? assets.gridCached($0) }) {
                    Image(uiImage: picture).resizable().scaledToFit().accessibilityHidden(true)
                } else {
                    drawn
                }
            }
            .contentShape(Rectangle())
            // asked again when a picture was stored or removed
            .task(id: "\(photo ?? "")|\(assets.revision)") {
                let read = await assets.gridPicture(photo ?? "")   // none without a picture
                if !Task.isCancelled { image = read }
            }
            .onDisappear { image = nil }   // the grid keeps the state of cards scrolled away; the cache decides what stays
    }

    private var drawn: some View {
        VStack(spacing: Theme.Space.s) {
            Text(model.cardName(key))
                .font(.card(15))
                .lineLimit(3)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
            HStack(spacing: Theme.Space.s) {
                if let card = model.data.cards[key] { CostCoin(card: card, size: 24) }
                if let box = model.boxOf(key) { Emblem(box: box, size: 26) }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(Theme.Space.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 6).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.ink.opacity(0.5), lineWidth: 1))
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
    var detail = ""

    var body: some View {
        HStack(spacing: 12) {
            if let card = model.data.cards[key] { CostBadge(card: card) }
            VStack(alignment: .leading, spacing: 2) {
                Text(model.cardName(key)).font(.text(16).weight(.semibold))
                if !detail.isEmpty { Text(detail).font(.text(14, relativeTo: .subheadline)).foregroundStyle(Theme.muted) }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let box = model.boxOf(key) { Emblem(box: box, size: 28) }
        }
        .foregroundStyle(Theme.text)
        .padding(.vertical, 8)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { DashedLine() }
    }
}

import PhotosUI
import SwiftUI

/// One card in detail: its picture, cost, types, box and text, the wiki and the box's rulebook.
struct CardSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(\.dismiss) private var dismiss
    let key: String
    @State private var picked: PhotosPickerItem?
    @State private var rulebook: RulebookKey?
    /// A member of the card's group, tapped under "Part of".
    @State private var member: CardKey?
    @State private var choosing = false
    @State private var chosen: String?
    /// The pile's picture swiped to; the photo buttons are for it.
    @State private var shown: String?
    @State private var camera = false
    @State private var picking = false
    /// The fair's choice sheets of "Photo ▾" and "…".
    @State private var photoOpen = false
    @State private var moreOpen = false
    /// Two fingers hold the picture enlarged over the sheet.
    @State private var lifted = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    gallery
                        .task(id: key) { assets.prefetch(items) }   // the pile's other pictures before the first flip
                    if let card = model.data.cards[key] {
                        // the same coin as on the table, and the type in the card's colour (#35, D21)
                        HStack(spacing: Theme.Space.m) {
                            if card.c != nil { CostCoin(card: card, size: 30) }
                            Text(card.t.map(model.typeName).joined(separator: " · "))
                                .font(.text(16).weight(.heavy))
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(Capsule().fill(Theme.band(card.t).first ?? Theme.sunk))
                                .foregroundStyle(Theme.bandText(card.t))
                        }
                        // the box with its emblem, and the name in the other language (web `.sub`)
                        let other: String? = card.n.count > 1 ? card.n[1 - Lang.index] : nil
                        let named: [String] = [model.data.boxID(of: key).map(model.boxName),
                                               other.flatMap { $0 == model.cardName(key) ? nil : "(\($0))" }].compactMap { $0 }
                        if !named.isEmpty {
                            HStack(spacing: Theme.Space.s) {
                                if let box = model.data.boxID(of: key) { Emblem(box: box, size: 26) }
                                Text(named.joined(separator: " "))
                                    .font(.text(14.5))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        Text(Lang.plain(Lang.pick(card.d)))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        extras(card)
                        links(card)
                    }
                }
                .font(.text(16))
                .padding(Theme.Space.l)
                .background(CloseGuard())
            }
            // swapping a card is the main job at the table: Replace · More · Photo stay at the bottom, in thumb reach,
            // with room under them for the page dots
            .safeAreaInset(edge: .bottom, spacing: 0) {
                WrapLayout(spacing: Theme.Space.s) {   // one row; at large text sizes they wrap instead of clipping
                    if let kingdom = model.currentGame?.kingdom, model.engine().slot(of: key, in: kingdom) != nil {
                        actions
                    }
                    photoButtons
                }
                .padding(.horizontal, Theme.Space.l)
                .padding(.top, Theme.Space.s)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity)
                .background(Theme.surface)
            }
            .background(Theme.surface)
            .navigationTitle(model.cardName(key))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(Theme.redText).accessibilityHidden(true) }
                        .accessibilityLabel(t("closeS"))
                }
                ToolbarItem(placement: .principal) { SheetTitle(title: model.cardName(key)) }
            }
        }
        .overlay(alignment: .bottom) { ToastView(announce: false) }
    }

    /// The extra rules folded away, and the other cards of its group (web `details`, `partOf`).
    @ViewBuilder private func extras(_ card: Card) -> some View {
        let rules = card.x ?? []
        let localized = Lang.index < rules.count ? rules[Lang.index] : nil
        if let extra = [localized, rules.first ?? nil].compactMap({ $0 }).first(where: { !$0.isEmpty }) {
            DisclosureGroup(t("details")) {
                Text(Lang.plain(extra)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
            }
            .tint(Theme.text)
        }
        let members = card.g.flatMap { model.data.groups[$0] }?.filter { $0 != key && model.data.cards[$0] != nil } ?? []
        if !members.isEmpty {
            Text(t("partOf") + ":").font(.text(15).weight(.bold)).padding(.top, 4)
            WrapLayout(spacing: 8, lineSpacing: 8, leading: true) {
                ForEach(members, id: \.self) { other in
                    Button(model.cardName(other)) { member = CardKey(id: other) }.buttonStyle(StallButtonStyle())
                }
            }
            .sheet(item: $member) { CardPager(start: $0.id, keys: []).environment(model).environment(assets) }
        }
    }

    /// The Dominion Strategy wiki page and, when imported, the box's rulebook (owned edition first).
    @ViewBuilder private func links(_ card: Card) -> some View {
        let english = key == "Archivist (Fan)" ? "Fan_cards" : (card.n.first ?? nil) ?? key
        if !key.hasPrefix("custom:"), let url = URL(string: "https://wiki.dominionstrategy.com/index.php/"
            + (english.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "")) {
            Link(t("wiki"), destination: url).font(.text(15).weight(.semibold))
        }
        if let box = model.data.boxID(of: key),
           let edition = Assets.editions(owned: model.settings.editions[box]).first(where: { assets.keys.contains("rule:\(box):\($0)") }) {
            Button("\(t("rulebook")) \(model.boxName(box))") { rulebook = RulebookKey(id: "rule:\(box):\(edition)") }
                .font(.text(15).weight(.semibold))
                .sheet(item: $rulebook) { RulebookView(key: $0.id) }
        }
    }

    /// A pile's or group's cards (web `photoItems`): the card itself, or the pile's own picture and its cards.
    private var items: [String] { model.data.flipItems(key, hasPicture: assets.keys.contains) }
    private var target: String {
        let items = items
        return shown.flatMap { items.contains($0) ? $0 : nil } ?? (items.contains(key) ? key : items.first ?? key)
    }

    /// The Boons and Hexes are wide all through, so their sheet needs no room for an upright card.
    private var wideDeck: Bool { model.data.cards[key]?.t.contains(where: CardData.decks.values.contains) ?? false }

    /// "Loot#Amphora" is shown as "Amphore" (web `itemName`).
    private func name(_ item: String) -> String {
        guard item.contains("#") else { return model.cardName(item) }
        return model.data.subCard(item, language: Lang.index)?.name ?? String(item.split(separator: "#").last ?? "")
    }

    /// The card's picture, or a pile's pictures to flip through by tapping, with the shown one's text (web `.pgal`).
    /// A tap, not a swipe: sideways belongs to the pager between the table's cards.
    @ViewBuilder private var gallery: some View {
        let items = items, target = target, index = items.firstIndex(of: target) ?? 0
        if items.count > 1 {
            Button {
                FairAudio.shared.play(.card)
                withAnimation(.snappy(duration: 0.25)) { shown = items[(index + 1) % items.count] }
            } label: {
                // a pile can mix upright and wide cards (Flag Bearer and Flag): the place stays as tall, so nothing jumps
                picture(target).frame(minHeight: wideDeck ? nil : Self.pictureHeight).id(target).transition(.opacity)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cardPicture")
            .accessibilityLabel(name(target))
            .accessibilityHint(t("tapToFlip"))
            HStack(spacing: 6) {
                ForEach(items, id: \.self) { item in
                    Circle().fill(item == target ? Theme.red : Theme.muted.opacity(0.35)).frame(width: 7, height: 7)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
            Text(verbatim: "\(name(target)) · \(index + 1) / \(items.count) · \(t("tapToFlip"))")
                .font(.text(14.5))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            if target != key, let card = model.data.cards[target] {
                Text(Lang.plain(Lang.pick(card.d))).frame(maxWidth: .infinity, alignment: .leading)
            } else if let sub = model.data.subCard(target, language: Lang.index), !sub.text.isEmpty {
                Text(Lang.plain(sub.text)).frame(maxWidth: .infinity, alignment: .leading)
            }
        } else if picture(of: key) != nil {
            picture(key)
        }
    }

    /// The sharp picture, else the table's while it is read; nothing while only the paper stand-in is there, so a wide
    /// card does not first show a tall sheet.
    private func picture(of key: String) -> UIImage? {
        assets.sharp(key) ?? assets.thumb(key).flatMap { $0 === Assets.blank ? nil : $0 }
    }

    /// The largest height of every card's picture, alone or in a pile, so all cards are equally large.
    static let pictureHeight: CGFloat = 420

    /// One card's picture; in a pile a camera sign and the name while it has none (web `.nophoto`).
    @ViewBuilder private func picture(_ item: String) -> some View {
        if let photo = picture(of: item) {
            Image(uiImage: photo).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .opacity(lifted ? 0 : 1)
                .background(PinchPeek(image: photo, lifted: $lifted))
                .frame(maxWidth: .infinity, maxHeight: Self.pictureHeight)
                .accessibilityLabel(name(item))
                .accessibilityIdentifier("cardPicture")
        } else {
            VStack(spacing: 8) {
                Image(systemName: "camera").font(.largeTitle).accessibilityHidden(true)
                Text(name(item)).font(.text(17).weight(.bold))
            }
            .foregroundStyle(Palette.textSecondary)
            .frame(maxWidth: .infinity).frame(height: Self.pictureHeight)
            .background(Palette.softFill, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    /// Take or pick a picture for the card (or the pile's card swiped to), or remove it, in one menu
    /// (web `addPhoto`, `replacePhoto`, `fromGallery`, `removePhoto`).
    private var photoButtons: some View {
        let target = target, has = assets.keys.contains(target)
        let photo = t(has ? "replacePhoto" : "addPhoto") + (items.count > 1 ? " – " + name(target) : "")
        return Button(t("photoMenu") + " ▾") { photoOpen = true }
        .buttonStyle(StallButtonStyle())
        .fairMenu($photoOpen, title: t("photoMenu")) {
            var rows: [FairChoice] = []
            if CameraPicker.available { rows.append(FairChoice(id: "camera", title: photo) { camera = true }) }
            rows.append(FairChoice(id: "fromGallery", title: t("fromGallery")) { picking = true })
            if has { rows.append(FairChoice(id: "removePhoto", title: t("removePhoto"), danger: true) { assets.remove(target) }) }
            return rows
        }
        .photosPicker(isPresented: $picking, selection: $picked, matching: .images)
        .camera(isPresented: $camera) { save($0, for: target) }
        .onChange(of: picked) {
            guard let picked else { return }
            Task {
                if let data = try? await picked.loadTransferable(type: Data.self) { save(data, for: target) }
                self.picked = nil
            }
        }
    }

    private func save(_ data: Data, for item: String) {
        Task {
            if !(await assets.putPicture(data, for: item)) { model.toast = t("rCorrupt") }
        }
    }

    /// Replace, and in "…" choose the replacement, keep it or block it (web card sheet); keeping a card is the lock on its pile.
    private var actions: some View {
        let kept = model.currentGame?.kingdom.locked.contains(key) ?? false
        return HStack(spacing: Theme.Space.s) {
            Button(t("replace")) {
                model.replace(key)
                dismiss()
            }
            Button { moreOpen = true } label: {
                Text(Image(systemName: "ellipsis")).accessibilityHidden(true)   // in a text line: as tall as "Replace" beside it
            }
            .accessibilityLabel(t("more"))
            .fairMenu($moreOpen, title: model.cardName(key)) {
                [FairChoice(id: "replaceWith", title: t("replaceWith")) { choosing = true },
                 FairChoice(id: "keep", title: t(kept ? "unkeep" : "keep")) {
                     FairAudio.shared.play(.wood(on: !kept))
                     model.toggleLock(key)
                 },
                 FairChoice(id: "block", title: model.settings.blocked.contains(key) ? t("unblock") : t("block"), danger: true) {
                     model.toggleBlock(key)
                     dismiss()
                 }]
            }
        }
        .buttonStyle(StallButtonStyle())
        .sheet(isPresented: $choosing, onDismiss: {
            guard let chosen else { return }
            self.chosen = nil
            model.replace(key, with: chosen)
            dismiss()
        }, content: {
            ReplacePicker(key: key) { chosen = $0 }.environment(model).environment(assets)
        })
    }
}

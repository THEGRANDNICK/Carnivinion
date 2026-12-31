import SwiftUI

/// Step 3: the kingdom laid out on a wooden table under a striped roof, like the web's `tableHTML`:
/// kingdom piles, landscapes, the basic supply, mats and tokens, what goes aside and each player's starting deck.
struct KingdomTable: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(DrawFlow.self) private var flow
    let kingdom: Kingdom
    /// The boxes in play, shown in the roof.
    var boxes: [String] = []
    /// Width of the page; the piles are sized from it like the web's grid.
    let width: CGFloat
    let order: ([String]) -> [String]
    /// The tapped card and the pile it zooms out of.
    let open: (String, String) -> Void

    @Environment(\.verticalSizeClass) private var sizeClass
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.lowScreen) private var low
    @State private var blackMarket = false
    @State private var landing = DealtIn.Landing()
    @Environment(\.dynamicTypeSize) private var typeSize

    private let gap = 14.0
    private var inner: CGFloat { width - 24 }
    /// A pile at most this wide; a phone sideways keeps them as small as upright, so a whole pile fits the low screen (#22).
    /// A little narrower on an iPad, so four to six fit a row there.
    private var most: CGFloat { sizeClass == .compact ? 150 : widthClass == .regular ? 170 : 190 }
    /// Two piles a row on an upright phone, so a card stays big enough to read (three were too small, owner 2026-12-18);
    /// as many as fit (up to six) on an iPad, the open iPhone Duo or a phone sideways.
    private var columns: Int { min(6, max(2, Int((inner - 8 + gap) / (most + gap)))) }
    private var kingdomWidth: CGFloat { min(most, (inner - 8 - gap * Double(columns - 1)) / Double(columns)) }
    private var smallWidth: CGFloat { min(128, (inner - 3 * gap) / 4) }

    var body: some View {
        let table = TableSetup(data: model.data, kingdom: kingdom, players: model.settings.players)
        VStack(alignment: .leading, spacing: Theme.Space.xxl) {
            section(t("kingdomT")) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(kingdomWidth), spacing: gap), count: columns),
                          spacing: Theme.Space.xl) {
                    ForEach(Array(table.kingdomPiles(order(kingdom.piles)).enumerated()), id: \.element.card) { index, pile in
                        PileCard(pile: pile, marks: pileMarks(pile.card, in: kingdom, name: model.cardName), lock: lockState(pile.card),
                                 width: kingdomWidth) { open(pile.card, pile.card) }
                            .modifier(ZoomSource(key: pile.card))
                            .modifier(DealtIn(index: index, dealt: flow.dealtAt, landing: landing))
                    }
                }
                .id(flow.dealtAt)   // a new deal lands whole, also the cards that were on the table before
                .padding(.trailing, 8)
                .frame(maxWidth: .infinity)
            }
            let lands = kingdom.landscapes + [kingdom.ally, kingdom.prophecy].compactMap { $0 }
            if !lands.isEmpty {
                section(t("landscapes")) {
                    row(lands.map { Pile(card: $0) }, wide: { _ in true })
                }
            }
            section(t("supplyT"), players: true) { row(table.basePiles, place: "supply") }
            if !table.matPiles.isEmpty { section(t("matsT")) { row(table.matPiles) } }
            if !table.aside.isEmpty { section(t("asideT")) { row(table.aside, place: "aside", wide: { $0.label == "druid" }) } }
            section(t("startDeckT") + " ", small: "(×\(model.settings.players))") { row(table.startDeck, place: "start") }
        }
        .padding(.horizontal, 12)
        // the mode sign hangs beside the "Kingdom" heading; at the largest text sizes on an upright phone above it
        .padding(.top, hasMode && typeSize.isAccessibilitySize && width < 500 ? 88 : 14)
        .padding(.bottom, 84)
        .background(TableTop())
        .overlay(alignment: .bottom) { TableProps().allowsHitTesting(false) }
        .padding(.top, low ? 52 : 58)
        .background(alignment: .top) {
            HStack { Pole(); Spacer(); Pole() }
                .padding(.horizontal, 10)
                .padding(.top, 30)
                .padding(.bottom, -26)
        }
        .overlay(alignment: .top) { modeSign }
        .overlay(alignment: .top) { StallRoof() }
        .overlay(alignment: .top) { roof }
        .padding(.top, low ? 6 : 22)   // less room above the roof on a low window
        .sheet(isPresented: $blackMarket) {
            BlackMarketSheet().environment(model).environment(assets).environment(flow)
        }
    }

    private var hasMode: Bool { kingdom.mode.map { $0 != "normal" } ?? false }

    /// On the roof: the box emblems in the stripes, the mode sign hanging on the right.
    private var roof: some View {
        ZStack(alignment: .top) {
            // on a wooden sign at the roof's left, so the emblems stand out from the stripes (owner 2026-12-19)
            HStack(spacing: 6) {
                // three at most; the rest behind "+n"
                // on dark wood: the box colour, light, with a dark rim (owner)
                ForEach(boxes.prefix(3), id: \.self) {
                    // each emblem keeps its own soft shadow on the wood (three small passes, not the whole sign's eight)
                    RoofEmblem(box: $0, size: 28, wash: 0.6).shadow(color: .black.opacity(0.4), radius: 2, y: 2)
                }
                if boxes.count > 3 { MoreBoxes(boxes: Array(boxes.dropFirst(3))) }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 9).fill(LinearGradient(colors: [Color(hex: 0x8A5E3C), Theme.woodDark],
                                                                               startPoint: .top, endPoint: .bottom)))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.gold, lineWidth: 2))
            // the sign's shadow, not one per emblem on it
            .background(BakedShadow(corner: 9, opacity: 0.4, radius: 2, y: 2))
            .rotationEffect(.degrees(-1))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 30)
            .frame(height: 40)
            .boxSheets()
        }
    }

    /// The mode sign hangs on two cords from behind the roof, so the cords start under its scallops and the sign is clear
    /// of them (owner 2026-12-19).
    @ViewBuilder private var modeSign: some View {
        if hasMode {
            VStack(spacing: 0) {
                HStack(spacing: 44) { cord; cord }
                ModePlaque(kingdom: kingdom)
            }
            .padding(.top, 52)
            .padding(.trailing, 18)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .offset(y: -28)
        }
    }

    private var cord: some View { Rectangle().fill(Theme.woodDark).frame(width: 2, height: 38) }

    private func section<Content: View>(_ title: String, small: String? = nil, players: Bool = false,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            // the largest text needs the whole line for a title: the players stand under it
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                let label = Text(title).font(.fair(17.5, relativeTo: .headline)) + Text(small ?? "").font(.text(14).weight(.bold))
                label.foregroundStyle(Color(hex: 0xFFF1D6))
                    // its hard shadow as a dark copy set 1 pt lower: a `.shadow` is drawn offscreen on every frame
                    .background(label.foregroundStyle(Color(hex: 0x3C230F).opacity(0.8)).offset(y: 1).accessibilityHidden(true))
                    .accessibilityAddTraits(.isHeader)
                if !typeSize.isAccessibilitySize { Spacer() }
                if players { PlayerStepper() }
            }
            .padding(.horizontal, 2)
            content()
        }
    }

    /// A centred, wrapping row of piles, mats and tokens (web `.frow`). `place` tells the same card in two rows apart.
    private func row(_ piles: [Pile], place: String = "", wide: @escaping (Pile) -> Bool = { _ in false }) -> some View {
        WrapLayout(spacing: gap, lineSpacing: 26, top: true) {   // tokens with a two-line name keep their coins in line
            ForEach(piles, id: \.self) { pile in
                if pile.card != "@mat:blackmarket", let perPlayer = TableSetup.mats[String(pile.card.dropFirst(5))],
                   pile.card.hasPrefix("@mat:") {
                    if perPlayer {
                        MatPiece(pile: pile, width: min(300, (inner - gap) / 2 * 1.8))
                    } else {
                        TokenPiece(pile: pile, width: min(110, (inner - 3 * gap) / 4))
                    }
                } else {
                    let isWide = wide(pile)
                    let opens = model.data.cards[pile.card] != nil ? pile.card : model.data.pileMembers(pile.card).first
                    PileCard(pile: pile, marks: pile.label.map { [t($0)] } ?? [],
                             lock: isWide ? lockState(pile.card) : .none,
                             width: isWide ? min(270, (inner - gap) / 2 * 1.45) : smallWidth, wide: isWide) {
                        if pile.card == "@mat:blackmarket" { blackMarket = true }
                        if let opens { open(opens, place + pile.card) }   // the Boons or Hexes deck: its first card, the sheet flips through the rest
                    }
                    .modifier(ZoomSource(key: place + pile.card))
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func lockState(_ key: String) -> PileCard.Lock {
        guard kingdom.supply.contains(key) || kingdom.landscapes.contains(key) else { return .none }
        return kingdom.locked.contains(key) ? .locked : .open
    }
}

/// Bane, Approaching Army, Obelisk and Trait marks on a pile (web `marks`).
func pileMarks(_ key: String, in kingdom: Kingdom, name: (String) -> String) -> [String] {
    var marks: [String] = []
    if key == kingdom.bane { marks.append(t("bane")) }
    if key == kingdom.army { marks.append(t("army")) }
    if key == kingdom.obelisk { marks.append(t("obelisk")) }
    for (trait, card) in kingdom.traits where card == key { marks.append(name(trait)) }
    return marks
}

/// One setup note as plain text; "colPart" and "platPart" values are texts of their own.
func setupText(_ note: (key: String, values: [String: String])) -> String {
    let values = note.values.mapValues { $0.hasSuffix("Part") ? t($0, ["v": note.values["v"] ?? ""]) : $0 }
    return Lang.plain(t(note.key, values))
}

/// The worn wooden table top (web `.tbl`): warm planks, dark seams, knots, rings and a burn mark.
struct TableTop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            // the rounded corners cut while drawing: a `.clipShape` on this screen-high canvas was drawn offscreen every frame
            context.clip(to: Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 18))
            let all = Path(CGRect(origin: .zero, size: size))
            context.fill(all, with: .linearGradient(Gradient(stops: [
                .init(color: Color(hex: 0xC3905C), location: 0), .init(color: Color(hex: 0xB07A45), location: 0.35),
                .init(color: Color(hex: 0xC49062), location: 0.6), .init(color: Color(hex: 0xAD7642), location: 0.85),
                .init(color: Color(hex: 0xBE8A57), location: 1)]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)))
            // grain
            for index in 0..<Int(size.height / 9) {
                let y = Double(index) * 9 + Double((index * 37) % 7)
                var grain = Path()
                grain.move(to: CGPoint(x: 0, y: y))
                grain.addCurve(to: CGPoint(x: size.width, y: y + Double(index % 3) - 1),
                               control1: CGPoint(x: size.width * 0.3, y: y - 2), control2: CGPoint(x: size.width * 0.7, y: y + 2))
                context.stroke(grain, with: .color(Color(hex: 0x593314).opacity(index.isMultiple(of: 2) ? 0.12 : 0.07)),
                               lineWidth: index.isMultiple(of: 3) ? 1.2 : 0.7)
            }
            // seams every 120 points
            var y = 118.0
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 2)), with: .color(Color(hex: 0x3A220E).opacity(0.55)))
                context.fill(Path(CGRect(x: 0, y: y + 2, width: size.width, height: 1)), with: .color(Color(hex: 0xFFEBC8).opacity(0.12)))
                y += 121
            }
            let stain = Color(hex: 0x46280F)
            for (x, top) in [(0.82, 0.11), (0.06, 0.6)] {
                context.fill(Path(ellipseIn: CGRect(x: size.width * x, y: size.height * top, width: 46, height: 22)),
                    with: .color(stain.opacity(0.35)))
            }
            for (x, top) in [(0.86, 0.36), (0.4, 0.04)] {
                context.stroke(Path(ellipseIn: CGRect(x: size.width * x - 37, y: size.height * top, width: 74, height: 74)),
                    with: .color(stain.opacity(0.18)), lineWidth: 5)
            }
            context.fill(Path(ellipseIn: CGRect(x: size.width * 0.7, y: size.height * 0.88, width: 34, height: 20)),
                with: .color(Color(hex: 0x190C04).opacity(0.4)))
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 46)), with: .linearGradient(
                Gradient(colors: [Color(hex: 0x140A04).opacity(0.38), .clear]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 46)))
            if scheme == .dark { context.fill(all, with: .color(Color(hex: 0x0C0E28).opacity(0.46))) }
        }
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color(hex: 0x3C230F).opacity(0.55), lineWidth: 3))
        .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(Theme.woodMid, lineWidth: 6).padding(-6))
        .background {
            // the table's shadow baked from its known outline: as `.shadow` it blurred the whole table offscreen on every frame
            RoundedRectangle(cornerRadius: 21).fill(Theme.woodMid)
                .background(BakedShadow(corner: 21, opacity: 0.3, radius: 14, y: 14)).padding(-6)
        }
    }
}

/// Tankard, spilled beer, coins, the raven and a candle at the foot of the table (web `.props`).
struct TableProps: View {
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image("puddle").resizable().frame(width: 190, height: 38).accessibilityHidden(true).opacity(0.95).offset(x: 84, y: 4)
            Image("tankard").resizable().frame(width: 104, height: 52).accessibilityHidden(true)
                .rotationEffect(.degrees(-6)).offset(x: 10, y: -10)
            HStack(alignment: .bottom, spacing: 0) {
                Spacer()
                Image("coins").resizable().frame(width: 52, height: 38.5).accessibilityHidden(true).padding(.bottom, 12)
                Image("raven").resizable().frame(width: 46, height: 42).accessibilityHidden(true)
                    .padding(.leading, 22).padding(.bottom, 14)
                Image("candle").resizable().frame(width: 46, height: 69).accessibilityHidden(true)
                    .padding(.leading, 6).padding(.trailing, 14).padding(.bottom, 6)
                    .background(RadialGradient(colors: [Color(hex: 0xFFC85A).opacity(0.38), .clear], center: .center,
                                               startRadius: 0, endRadius: 50)
                        .frame(width: 118, height: 118).offset(y: -20))
            }
        }
        .frame(height: 84, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// The − n + Spieler control in the supply title (web `.tbl h4 .stepper`).
struct PlayerStepper: View {
    @Environment(AppModel.self) private var model
    var onWood = true

    var body: some View {
        HStack(spacing: 6) {
            stepButton("−", by: -1)
            Text("\(model.settings.players)")
                .font(.fair(21))
                .frame(minWidth: 26)
                .rolls(Double(model.settings.players))
            stepButton("+", by: 1)
            Text(t("players")).font(.text(15).weight(.bold)).lineLimit(1).fixedSize()
        }
        .foregroundStyle(onWood ? Color(hex: 0xFFF1D6) : Theme.text)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(model.settings.players) " + t("players"))
        .accessibilityAdjustableAction { direction in
            model.settings.players = min(6, max(2, model.settings.players + (direction == .increment ? 1 : -1)))
        }
    }

    private func stepButton(_ label: String, by step: Int) -> some View {
        Button {
            FairAudio.shared.play(.wood(on: true))
            withAnimation { model.settings.players = min(6, max(2, model.settings.players + step)) }
        } label: {
            Text(label)
                .font(.text(18).weight(.heavy))
                .foregroundStyle(Theme.goldInk)
                .frame(width: 34, height: 34)
                .background(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 9, bottomTrailingRadius: 9,
                    topTrailingRadius: 4)
                    .fill(onWood ? Color(hex: 0xFFF3DF).opacity(0.9) : Color(hex: 0xE6BD86)))
                .shadow(color: .black.opacity(0.4), radius: 1.5, y: 2)
        }
        .buttonStyle(PressStyle())
    }
}

/// Vertical stripes in turn, for awning edges.
struct Stripes: View {
    let colours: [Color]
    let width: Double
    /// Rounded top corners (a card's name band), cut while drawing instead of by a clip on the card.
    var top: CGFloat = 0

    var body: some View {
        Canvas { context, size in
            if top > 0 {
                context.clip(to: UnevenRoundedRectangle(topLeadingRadius: top, topTrailingRadius: top)
                    .path(in: CGRect(origin: .zero, size: size)))
            }
            var x = 0.0
            var index = 0
            while x < size.width {
                context.fill(Path(CGRect(x: x, y: 0, width: width, height: size.height)), with: .color(colours[index % colours.count]))
                x += width
                index += 1
            }
        }
    }
}


/// A box in the roof: a tap opens its sheet, a long press locks it out of the next Go, crossed out, and another lets it
/// back in (owner 2026-12-20).
struct RoofEmblem: View {
    @Environment(AppModel.self) private var model
    @Environment(DrawFlow.self) private var flow
    @Environment(\.openBox) private var openBox
    let box: String
    var size: CGFloat
    var wash: Double?

    var body: some View {
        let locked = flow.lockedBoxes.contains(box)
        Emblem(box: box, size: size, wash: wash)
            .environment(\.openBox, nil)
            .saturation(locked ? 0 : 1)
            .opacity(locked ? 0.6 : 1)
            .overlay {
                if locked {
                    Cross().stroke(Theme.red, style: StrokeStyle(lineWidth: max(3, size / 9), lineCap: .round))
                    .padding(size * 0.12)
                    .shadow(color: .black.opacity(0.4), radius: 0, y: 1)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: size, height: size)
            .contentShape(Rectangle())
            .onTapGesture { openBox?(box) }
            .onLongPressGesture(minimumDuration: 0.4) {
                withAnimation(.spring(duration: 0.25)) { flow.toggleLock(box) }
            }
            .sensoryFeedback(.impact, trigger: locked)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.boxName(box))
            .accessibilityValue(locked ? t("boxLocked") : "")
            .accessibilityHint(t("boxLockHint"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { openBox?(box) }
            .accessibilityAction(named: t(locked ? "boxUnlock" : "boxLock")) { flow.toggleLock(box) }
    }
}

/// The red cross over a locked box.
private struct Cross: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: rect.origin)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}

/// "+n" in the roof for the boxes past the third; a tap shows them all, each opening its box as in the roof.
struct MoreBoxes: View {
    let boxes: [String]
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            Text("+\(boxes.count)")
                .font(.text(12).weight(.heavy))
                .foregroundStyle(Theme.ink)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color(hex: 0xFBF6E9)))
                .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 2))
                .contentShape(Circle().inset(by: -6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t("moreBoxes", ["n": "\(boxes.count)"]))
        .popover(isPresented: $open) {
            WrapLayout(spacing: 8, lineSpacing: 8) {
                ForEach(boxes, id: \.self) { Emblem(box: $0, size: 40) }
            }
            .frame(width: CGFloat(min(boxes.count, 5)) * 48 - 8)   // five a row at most, so it fits a phone
            .padding(Theme.Space.m)
            .presentationCompactAdaptation(.popover)
            .presentationBackground(Theme.surface)
        }
    }
}


/// The header's sort stall: the icon of the order in use (cost, name, box); a tap moves to the next. Same setting as in Optionen.
struct SortButton<Label: View>: View {
    @Environment(AppModel.self) private var model
    @ViewBuilder let label: (AnyView) -> Label

    private static var orders: [(CardSort, String, String)] {
        [(.cost, "", "sCost"), (.name, "character", "sName"), (.box, "shippingbox.fill", "sSet")]
    }

    var body: some View {
        let orders = Self.orders
        let index = orders.firstIndex { $0.0 == model.settings.sort } ?? 0
        Button {
            model.settings.sort = orders[(index + 1) % orders.count].0
        } label: {
            // ↕ says "order", the second icon which one
            label(AnyView(HStack(spacing: 1) {
                Image(systemName: "arrow.up.arrow.down").font(.system(size: 11, weight: .heavy))
                IconSwap(value: index) { index in
                    if orders[index].0 == .cost {
                        // Dominion's money: a gold coin, as on every card's cost, not a dollar sign (owner 2026-12-19)
                        Circle()
                            .fill(CostCoin.gold(size: 15))
                            .overlay(Circle().strokeBorder(CostCoin.rim, lineWidth: 1.5))
                            .frame(width: 15, height: 15)
                    } else {
                        Image(systemName: orders[index].1).font(.system(size: 17, weight: .heavy)).accessibilityHidden(true)
                    }
                }
            }
            .foregroundStyle(Theme.redText)
            .padding(.top, 3)))
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: model.settings.sort)
        .accessibilityLabel(t("sortBy"))
        .accessibilityValue(t(orders[index].2))
        .accessibilityHint(t("sortNext"))
        .accessibilityIdentifier("headerSort")
    }
}

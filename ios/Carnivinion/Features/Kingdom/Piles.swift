import SwiftUI

/// A pile on the table as a stack of cards (web `pileHTML`): coloured name band, box emblem or symbol,
/// types, cost coin, the pile size and, for kingdom piles, the lock.
struct PileCard: View {
    enum Lock { case none, open, locked }

    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    let pile: Pile
    var marks: [String] = []
    var lock = Lock.none
    let width: CGFloat
    var wide = false
    let open: () -> Void

    var body: some View {
        let card = model.data.cards[pile.card]
        let types = card?.t ?? (pile.card == "@Boons" ? ["Boon"] : pile.card == "@Hexes" ? ["Hex"] : [])
        let height = wide ? width * 5 / 7.6 : width * 6.8 / 5   // a little shorter than a real card
        Button(action: open) { face(card, types: types, height: height) }
            .buttonStyle(PressStyle())
            .accessibilityLabel(([name] + marks + (pile.count > 1 ? ["\(pile.count)×"] : [])).joined(separator: ", "))
            .accessibilityIdentifier(lock == .none ? "" : "tablePile")
            .modifier(PileMenu(card: pile.card, on: lock != .none))
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(marks, id: \.self) { mark in
                        Text(mark)
                            .font(.text(10, relativeTo: .caption2).weight(.heavy))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .background(RoundedRectangle(cornerRadius: 2).fill(Theme.red))
                            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 2)
                    }
                }
                .frame(maxWidth: width * 1.1, alignment: .leading)
                .offset(x: -4, y: height * 0.22)
                .allowsHitTesting(false)
            }
            .overlay(alignment: .bottomTrailing) {
                if pile.count > 1 { PileCount(count: pile.count).offset(x: 10, y: 12) }
            }
            .overlay(alignment: .topTrailing) {
                if lock != .none {
                    Button { FairAudio.shared.play(.wood(on: lock != .locked)); model.toggleLock(pile.card) } label: {
                        Image(lock == .locked ? "lock" : "unlock").resizable().frame(width: 21, height: 21).accessibilityHidden(true)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(lock == .locked ? Theme.red : Theme.paper))
                            .shadow(color: .black.opacity(0.4), radius: 2, y: 2)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: lock)
                    .offset(x: 17, y: -17)
                    .accessibilityLabel("\(model.cardName(pile.card)): \(t(lock == .locked ? "unkeep" : "keep"))")   // "Moat: keep"
                }
            }
            .rotationEffect(.degrees(tilt(pile.card)))
            .opacity(model.settings.blocked.contains(pile.card) ? 0.4 : 1)
    }

    /// The card's own picture, else one of its pile's, also a Knight's or Castle's (web `photoFor`).
    /// Not a related card's: a Prize does not borrow Tournament's picture, nor Madman Hermit's.
    private func picture(_ card: Card?) -> UIImage? {
        assets.image(pile.card)
            ?? model.data.pileMembers(pile.card).lazy.compactMap { assets.image($0) }.first
            ?? (pile.card == "Trash" ? assets.setupImage("trash") : nil)
    }

    /// The art window: the art of the player's picture, else the box emblem, else the base card's symbol.
    @ViewBuilder private func art(_ card: Card?) -> some View {
        if let photo = picture(card) {
            // only the art of the player's own picture (its name and text are on the pile already); the box emblem
            // small on the right; landscape cards keep the whole picture, kept to the top: their art sits differently
            Color.clear.overlay(alignment: wide ? .top : .center) {
                Image(uiImage: wide ? photo : Self.art(of: photo)).resizable().scaledToFill()
            }
            .clipped()
            .overlay(alignment: .topTrailing) {
                if let box = model.data.boxID(of: pile.card) { Emblem(box: box, size: min(28, max(20, width * 0.22))).padding(4) }
            }
        } else if let box = model.data.boxID(of: pile.card) {
            Emblem(box: box, size: min(width * 0.44, (wide ? width * 5 / 7.6 : width * 6.8 / 5) * 0.34)).opacity(0.9)
        } else {
            BaseSymbol(tag: pile.card).frame(width: width * 0.5, height: width * 0.5)
        }
    }

    /// The art of a photographed card: below its name banner, above its text box, inside its frame.
    /// A fixed share of the picture, so a photo with a wide border or taken askew is cut a little off.
    static func art(of photo: UIImage) -> UIImage {
        guard let cg = photo.cgImage else { return photo }
        let w = Double(cg.width), h = Double(cg.height)
        let rect = CGRect(x: w * 0.075, y: h * 0.115, width: w * 0.85, height: h * 0.41).integral
        return cg.cropping(to: rect).map { UIImage(cgImage: $0) } ?? photo
    }

    private var name: String { pile.name.map { t($0) } ?? model.cardName(pile.card) }

    private func face(_ card: Card?, types: [String], height: CGFloat) -> some View {
        let band = Theme.band(types)
        let coin = min(32, max(20, width * 0.24))
        let shape = RoundedRectangle(cornerRadius: 6)
        let rim = width * 0.05
        return ZStack {
            // a blank Dominion-style card: black border, the body in the type colours, scrolls for name and types
            Color(hex: 0x17120E)
            HStack(spacing: 0) { ForEach(Array(band.enumerated()), id: \.offset) { $0.element } }
                .overlay(LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.18)], startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .padding(rim)
            // the wooden poles the scrolls hang on, down both sides
            HStack {
                CardPole(width: max(3.5, width * 0.045))
                Spacer(minLength: 0)
                CardPole(width: max(3.5, width * 0.045))
            }
            .padding(.horizontal, rim * 1.1)
            .padding(.vertical, rim * 0.9)
            VStack(spacing: 0) {
                Text(name)
                    .font(.card(min(16.8, max(9.9, width * 0.125))))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity, minHeight: height * 0.15)
                    .background(ScrollBanner())
                // the art from scroll to scroll between the poles: the picture, or the emblem on the type colour
                art(card)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .padding(.horizontal, rim * 1.1 + max(3.5, width * 0.045))
                Text(types.map(model.typeName).joined(separator: " – "))
                    .font(.text(min(15.2, max(9.6, width * 0.115)), relativeTo: .caption).weight(.heavy))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.ink)
                    // as much room on both sides as the cost badge takes (coin, debt, potion), so the types stay centred beside it
                    .padding(.horizontal, card.map { CostCoin.width(of: $0, size: coin) + 5 } ?? 6)
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, minHeight: height * 0.13)
                    .background(ScrollBanner())
            }
            .padding(.vertical, rim * 1.3)
            .padding(.horizontal, rim * 0.5)
        }
        .frame(width: width, height: height)
        .background(Theme.paper)
        .overlay(alignment: .bottomLeading) {
            if let card { CostCoin(card: card, size: coin).padding(2) }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.ink, lineWidth: 1.5))
        .overlay { if lock == .locked { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.red, lineWidth: 3).padding(-3.5) } }
        .background {
            if pile.count > 1 {
                ForEach((1...6).reversed(), id: \.self) { step in
                    shape.fill(step.isMultiple(of: 2) ? Theme.ink : Color(hex: 0xEDE2C6))
                        .offset(x: Double(step), y: Double(step) * 1.5)
                }
            }
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.4), radius: pile.count > 1 ? 6 : 5, x: pile.count > 1 ? 9 : 3, y: pile.count > 1 ? 14 : 5)
    }
}

/// Long-press on a kingdom or landscape pile: replace, choose, keep or block it without opening the card.
struct PileMenu: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    let card: String
    let on: Bool
    @State private var choosing = false
    @State private var chosen: String?
    @State private var open = false

    @ViewBuilder func body(content: Content) -> some View {
        if on {
            let kept = model.currentGame?.kingdom.locked.contains(card) == true
            content
                // a long press opens the fair's choice sheet, not the system's context menu; a tap still opens the card
                .highPriorityGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in open = true })
                .accessibilityAction(named: t("more")) { open = true }
                .fairMenu($open, title: model.cardName(card)) {
                    [FairChoice(id: "replace", title: t("replace")) {
                        FairAudio.shared.play(.card)
                        model.replace(card)
                    },
                     FairChoice(id: "replaceWith", title: t("replaceWith")) { choosing = true },
                     FairChoice(id: "keep", title: t(kept ? "unkeep" : "keep")) {
                         FairAudio.shared.play(.wood(on: !kept))
                         model.toggleLock(card)
                     },
                     FairChoice(id: "block", title: t(model.settings.blocked.contains(card) ? "unblock" : "block"), danger: true) {
                         FairAudio.shared.play(.card)
                         model.toggleBlock(card)
                     }]
                }
                .sheet(isPresented: $choosing, onDismiss: {
                    guard let chosen else { return }
                    self.chosen = nil
                    FairAudio.shared.play(.card)
                    model.replace(card, with: chosen)
                }, content: {
                    ReplacePicker(key: card) { chosen = $0 }.environment(model).environment(assets)
                })
        } else {
            content
        }
    }
}

/// The small tilt of a pile on the table, the same for a card every time (web `hashRot`).
func tilt(_ tag: String) -> Double {
    var hash: Int32 = 0
    for unit in tag.utf16 { hash = hash &* 31 &+ Int32(unit) }
    return Double(abs(Int(hash)) % 50) / 10 - 2.5
}

/// A mat as a green felt board with a gold edge (web `.matpiece`).
struct MatPiece: View {
    @Environment(Assets.self) private var assets
    let pile: Pile
    let width: CGFloat

    var body: some View {
        let name = t(pile.name ?? pile.card)
        let photo = assets.setupImage(String(pile.card.dropFirst(5)))   // web `setupPhoto`: the player's picture of the mat
        VStack(spacing: 6) {
            Text(photo == nil ? name : "")
                .font(.fair(min(20.8, max(15.2, width * 0.075))))
                .foregroundStyle(Theme.paleGold)
                .multilineTextAlignment(.center)
                .shadow(color: .black.opacity(0.5), radius: 1, y: 2)
                .padding(.horizontal, 14)
                .frame(width: width, height: width * 9 / 16)
                .background(RadialGradient(colors: [Color(hex: 0x5E7D48), Color(hex: 0x3F5A30), Color(hex: 0x2E4424)],
                                           center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: width * 0.6))
                .overlay { if let photo { Image(uiImage: photo).resizable().scaledToFill() } }
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.wood, lineWidth: 4))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.gold, lineWidth: 2).padding(4))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .shadow(color: .black.opacity(0.4), radius: 7, y: 8)
                .overlay(alignment: .bottomTrailing) {
                    if pile.count > 1 { PileCount(count: pile.count).offset(x: 6, y: 10) }
                }
            Text(name).font(.card(13.6)).foregroundStyle(Color(hex: 0xFFF1D6)).shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
                .multilineTextAlignment(.center)
        }
        .rotationEffect(.degrees(tilt(pile.card)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name + (pile.count > 1 ? ", \(pile.count)" : ""))
    }
}

/// Tokens as a stack of gold coins (web `.tokpiece`).
struct TokenPiece: View {
    @Environment(Assets.self) private var assets
    let pile: Pile
    let width: CGFloat

    var body: some View {
        let name = t(pile.name ?? pile.card)
        let key = String(pile.card.dropFirst(5))
        let size = width * 0.78
        VStack(spacing: 6) {
            ZStack {
                if let photo = assets.setupImage(key) {   // web `setupPhoto`: the player's picture of the token
                    Image(uiImage: photo).resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
                } else if key.hasPrefix("adv") && key != "adv" {
                    Text(label(key, name: name))
                        .font(.card(min(16, max(11.5, width * 0.12))))
                        .foregroundStyle(Theme.goldInk)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 8)
                } else {
                    BaseSymbol(tag: pile.card).frame(width: size * 0.8, height: size * 0.8)
                }
            }
            .frame(width: size, height: size)
            .background(Circle().fill(RadialGradient(colors: [Color(hex: 0xFFE28A), Color(hex: 0xE2B63C), Color(hex: 0xA8791A)],
                                                     center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.7)))
            .overlay(Circle().strokeBorder(Color(hex: 0x78500A).opacity(0.5), lineWidth: 3))
            .background {
                Circle().fill(Color(hex: 0x6E4F18)).offset(y: 6)
                Circle().fill(Color(hex: 0x8A6420)).offset(y: 3)
            }
            .shadow(color: .black.opacity(0.45), radius: 6, y: 10)
            Text(name).font(.card(13.6)).foregroundStyle(Color(hex: 0xFFF1D6)).shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
                .multilineTextAlignment(.center)
        }
        .frame(width: width)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }

    /// The word on an Adventures token: the web's short names, or the name without "Marker"/"token".
    private func label(_ key: String, name: String) -> String {
        let short = ["advtrashing": ["Trash", "Entsorgen"], "advjourney": ["Journey", "Reise"], "advestate": ["Estate", "Anwesen"]]
        if let words = short[key] { return words[Lang.index] }
        return name.replacingOccurrences(of: #"^Marker\s*|\s*token$"#, with: "", options: .regularExpression)
    }
}

/// The picture of a basic card or a token supply (web `baseSym`), drawn in a 40 × 40 box.
struct BaseSymbol: View {
    let tag: String

    private struct Base {
        let kind: String
        let colour: Int
        let value: String
    }

    private static let base: [String: Base] = [
        "Copper": Base(kind: "coin", colour: 0xB8733A, value: "1"),
        "Silver": Base(kind: "coin", colour: 0xBFC6CC, value: "2"),
        "Gold": Base(kind: "coin", colour: 0xE2B63C, value: "3"),
        "Platinum": Base(kind: "coin", colour: 0xDDE3EA, value: "5"),
        "Estate": Base(kind: "vp", colour: 0x6E9E4B, value: "1"),
        "Duchy": Base(kind: "vp", colour: 0x6E9E4B, value: "3"),
        "Province": Base(kind: "vp", colour: 0x6E9E4B, value: "6"),
        "Colony": Base(kind: "vp", colour: 0x6E9E4B, value: "10"),
        "Curse": Base(kind: "vp", colour: 0x8A56AE, value: "-1"),
        "Potion": Base(kind: "pot", colour: 0x3F6FB0, value: ""),
        "Trash": Base(kind: "trash", colour: 0x4E4A5C, value: "")
    ]

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 40
            context.scaleBy(x: scale, y: scale)
            Self.draw(kind, colour: Color(hex: Self.base[tag]?.colour ?? 0), value: Self.base[tag]?.value ?? "", in: &context)
        }
        .accessibilityHidden(true)
    }

    private var kind: String {
        tag.hasPrefix("@mat:") ? (tag == "@mat:blackmarket" ? "deck" : TableSetup.mats[String(tag.dropFirst(5))] == true ? "mat" : "tok")
            : Self.base[tag]?.kind ?? ""
    }

    private static func draw(_ kind: String, colour: Color, value: String, in context: inout GraphicsContext) {
        let ink = Theme.ink
        switch kind {
        case "coin":
            let disc = Path(ellipseIn: CGRect(x: 2, y: 2, width: 36, height: 36))
            context.fill(disc, with: .color(colour))
            context.stroke(disc, with: .color(Theme.woodDark), lineWidth: 1.5)
            context.stroke(Path(ellipseIn: CGRect(x: 6.5, y: 6.5, width: 27, height: 27)), with: .color(.black.opacity(0.25)),
                lineWidth: 1.2)
            context.draw(Text(value).font(.fair(19)).foregroundColor(ink), at: CGPoint(x: 20, y: 21))
        case "vp":
            context.scaleBy(x: 40 / 44, y: 40 / 44)
            var shield = Path()
            shield.move(to: CGPoint(x: 4, y: 4))
            shield.addLine(to: CGPoint(x: 36, y: 4))
            shield.addLine(to: CGPoint(x: 36, y: 22))
            shield.addCurve(to: CGPoint(x: 20, y: 42), control1: CGPoint(x: 36, y: 32), control2: CGPoint(x: 28, y: 38))
            shield.addCurve(to: CGPoint(x: 4, y: 22), control1: CGPoint(x: 12, y: 38), control2: CGPoint(x: 4, y: 32))
            shield.closeSubpath()
            context.fill(shield, with: .color(colour))
            context.stroke(shield, with: .color(ink), lineWidth: 1.5)
            context.draw(Text(value).font(.fair(value.count > 1 ? 15 : 19)).foregroundColor(.white), at: CGPoint(x: 20, y: 22))
        case "pot":
            var flask = Path()
            flask.addLines([CGPoint(x: 16, y: 5), CGPoint(x: 24, y: 5), CGPoint(x: 24, y: 14), CGPoint(x: 33, y: 30),
                            CGPoint(x: 29.5, y: 36), CGPoint(x: 10.5, y: 36), CGPoint(x: 7, y: 30), CGPoint(x: 16, y: 14)])
            flask.closeSubpath()
            context.fill(flask, with: .color(colour))
            context.stroke(flask, with: .color(ink), lineWidth: 1.5)
            context.stroke(Path { $0.addLines([CGPoint(x: 11, y: 25), CGPoint(x: 29, y: 25)]) }, with: .color(.white.opacity(0.6)),
                lineWidth: 2)
        case "mat":
            context.fill(Path(roundedRect: CGRect(x: 3, y: 9, width: 34, height: 22), cornerRadius: 3), with: .color(Color(hex: 0xC9A56B)))
            context.stroke(Path(roundedRect: CGRect(x: 3, y: 9, width: 34, height: 22), cornerRadius: 3),
                with: .color(Theme.woodDark), lineWidth: 1.5)
        case "tok":
            context.fill(Path(ellipseIn: CGRect(x: 7, y: 24, width: 26, height: 10)), with: .color(Color(hex: 0xA8791A)))
            context.fill(Path(CGRect(x: 7, y: 17, width: 26, height: 12)), with: .color(Color(hex: 0xC9912A)))
            let top = Path(ellipseIn: CGRect(x: 7, y: 12, width: 26, height: 10))
            context.fill(top, with: .color(Color(hex: 0xE2B63C)))
            context.stroke(top, with: .color(Color(hex: 0x8A6420)), lineWidth: 1)
            context.stroke(Path(ellipseIn: CGRect(x: 12, y: 14, width: 16, height: 6)),
                with: .color(Color(hex: 0x8A6420).opacity(0.6)), lineWidth: 1)
        case "deck":
            var back = context
            back.rotate(by: .degrees(-8))
            back.fill(Path(roundedRect: CGRect(x: 6, y: 9, width: 20, height: 28), cornerRadius: 2), with: .color(Color(hex: 0x3A3464)))
            context.fill(Path(roundedRect: CGRect(x: 11, y: 6, width: 20, height: 28), cornerRadius: 2), with: .color(Color(hex: 0x4E4A7A)))
            context.stroke(Path(roundedRect: CGRect(x: 11, y: 6, width: 20, height: 28), cornerRadius: 2), with: .color(ink), lineWidth: 1)
            context.stroke(Path { $0.addLines([CGPoint(x: 16, y: 14), CGPoint(x: 21, y: 20), CGPoint(x: 16, y: 26)])
                $0.addLines([CGPoint(x: 21, y: 14), CGPoint(x: 26, y: 20), CGPoint(x: 21,
                    y: 26)]) }, with: .color(Theme.gold), lineWidth: 1.6)
        case "trash":
            var bin = Path()
            bin.addLines([CGPoint(x: 9, y: 12), CGPoint(x: 31, y: 12), CGPoint(x: 29, y: 36), CGPoint(x: 11, y: 36)])
            bin.closeSubpath()
            context.fill(bin, with: .color(colour))
            context.stroke(bin, with: .color(ink), lineWidth: 1.5)
        default:
            break
        }
    }
}

/// The cost as a gold coin, with debt and potion beside it (web `costHTML`).
struct CostCoin: View {
    let card: Card
    var size = 30.0

    /// The coin is left out when debt alone is the cost.
    static func showsCoin(_ card: Card) -> Bool { card.c != nil && (card.coins > 0 || card.dc == nil) }

    /// How wide the badge is: a coin and a debt hexagon are `size` each, the potion two thirds, one point between them.
    static func width(of card: Card, size: Double) -> Double {
        let parts = [showsCoin(card) ? size : nil, card.dc.map { _ in size }, card.p.map { _ in size * 0.66 }].compactMap { $0 }
        return parts.reduce(0, +) + Double(max(0, parts.count - 1))
    }

    var body: some View {
        HStack(spacing: 1) {
            if Self.showsCoin(card) {
                Text(card.c ?? "")
                    .font(.text(size * 0.52, relativeTo: .subheadline).weight(.heavy))
                    .foregroundStyle(Theme.goldInk)
                    .frame(minWidth: size, minHeight: size)
                    .background(Circle().fill(RadialGradient(colors: [Color(hex: 0xFFE28A), Theme.gold, Color(hex: 0xC98E12)],
                                                             center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.6)))
                    // metal: a light sheen on the upper half and a rim lit from the top left
                    .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center))
                        .padding(size * 0.1))
                    .overlay(Circle().strokeBorder(LinearGradient(colors: [Color(hex: 0xFFF1B8), Color(hex: 0xA8740C)],
                                                                  startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2))
                    .shadow(color: .black.opacity(0.25), radius: 1.5, y: 2)
            }
            if let debt = card.dc {
                Text("\(debt)")
                    .font(.text(size * 0.52, relativeTo: .subheadline).weight(.heavy))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Hexagon().fill(Color(hex: 0xB5462F)))
            }
            if card.p != nil {
                UnevenRoundedRectangle(topLeadingRadius: size * 0.26, bottomLeadingRadius: size * 0.33,
                                       bottomTrailingRadius: size * 0.33, topTrailingRadius: size * 0.26)
                    .fill(Color(hex: 0x3F6FB0))
                    .frame(width: size * 0.66, height: size)
            }
        }
    }
}

/// A dark wooden pole with brass knobs, down the side of a card.
struct CardPole: View {
    let width: Double

    var body: some View {
        RoundedRectangle(cornerRadius: width / 2)
            .fill(LinearGradient(colors: [Color(hex: 0x8A5A32), Color(hex: 0x3B2414), Color(hex: 0x6A4224)],
                                 startPoint: .leading, endPoint: .trailing))
            .frame(width: width)
            .overlay(alignment: .top) { knob }
            .overlay(alignment: .bottom) { knob }
    }

    private var knob: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(hex: 0xE8E2D2), Color(hex: 0x8C8577)], center: UnitPoint(x: 0.35, y: 0.3),
                                 startRadius: 0, endRadius: width))
            .frame(width: width * 1.8, height: width * 1.8)
    }
}

/// The parchment scroll a card's name and types sit on, curled at both ends.
struct ScrollBanner: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(LinearGradient(colors: [Color(hex: 0xFBF8EF), Color(hex: 0xE2D9C6)], startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Color(hex: 0x8F826F).opacity(0.7), lineWidth: 0.8))
            .overlay {
                HStack {
                    curl
                    Spacer(minLength: 0)
                    curl
                }
                .padding(.vertical, -2)
            }
    }

    private var curl: some View {
        Capsule()
            .fill(LinearGradient(colors: [Color(hex: 0xCFC4AE), .white, Color(hex: 0xBFB39B)], startPoint: .leading, endPoint: .trailing))
            .overlay(Capsule().strokeBorder(Color(hex: 0x8F826F).opacity(0.6), lineWidth: 0.6))
            .frame(width: 4)
    }
}

/// Debt's six-sided token.
struct Hexagon: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines([CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.25),
                           CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.75), CGPoint(x: rect.midX, y: rect.maxY),
                           CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.75), CGPoint(x: rect.minX,
                               y: rect.minY + rect.height * 0.25)])
            path.closeSubpath()
        }
    }
}

/// How many cards a pile has, as a small wooden disc with a gold rim (web `.pcount`).
struct PileCount: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(.text(12.8, relativeTo: .caption).weight(.heavy).monospacedDigit())
            .foregroundStyle(Color(hex: 0xFFF3DF))
            .frame(minWidth: 28, minHeight: 28)
            .background(Circle().fill(RadialGradient(colors: [Color(hex: 0x8A5E3C), Color(hex: 0x5A3B27)],
                                                     center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 20)))
            .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 2))
            .shadow(color: .black.opacity(0.4), radius: 2.5, y: 3)
    }
}

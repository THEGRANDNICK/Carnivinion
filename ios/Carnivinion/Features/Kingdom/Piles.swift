import SwiftUI
import UIKit

/// A pile on the table as a stack of cards (web `pileHTML`): coloured name band, box emblem or symbol,
/// types, cost coin, the pile size and, for kingdom piles, the lock.
struct PileCard: View {
    enum Lock { case none, open, locked }

    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(\.dynamicTypeSize) private var typeSize
    let pile: Pile
    var marks: [String] = []
    /// Picked by hand: said with the name; the picker draws the tick.
    var picked = false
    var lock = Lock.none
    let width: CGFloat
    var wide = false
    let open: () -> Void

    var body: some View {
        let card = model.data.cards[pile.card]
        let types = card?.t ?? (pile.card == "@Boons" ? ["Boon"] : pile.card == "@Hexes" ? ["Hex"] : [])
        let height = wide ? width * 5 / 7.6 : width * 6.8 / 5   // a little shorter than a real card
        Button {
            // a long press already opened the choice sheet: its release is no tap
            if PileMenu.held { PileMenu.held = false; return }
            open()
        } label: { face(card, types: types, height: height) }
            .buttonStyle(PressStyle())
            .accessibilityLabel(([name] + marks + (picked ? ["✓"] : [])
                + (pile.count > 1 ? ["\(pile.count)×"] : [])).joined(separator: ", "))
            .accessibilityIdentifier(lock == .none ? "" : "tablePile")
            .modifier(PileMenu(card: pile.card, on: lock != .none))
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(marks, id: \.self) { mark in
                        Text(mark)
                            .font(.text(10, relativeTo: .caption2).weight(.heavy))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.3)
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
                        // small on three-a-row piles (#33), so it sits on the corner and not on the name; the tap area stays 44 pt
                        IconSwap(value: lock == .locked) {
                            Image($0 ? "lock" : "unlock").resizable().frame(width: lockSize * 0.7, height: lockSize * 0.7)
                                .accessibilityHidden(true)
                        }
                            .frame(width: lockSize, height: lockSize)
                            .background(Circle().fill(lock == .locked ? Theme.red : Theme.paper))
                            .overlay(Circle().strokeBorder(lock == .locked ? .clear : Theme.line, lineWidth: 1))
                            .background(BakedShadow(corner: lockSize / 2, opacity: 0.4, radius: 2, y: 2))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: lock)
                    .offset(x: 22 - lockSize / 6, y: -(22 - lockSize / 6))
                    .accessibilityLabel("\(model.cardName(pile.card)): \(t(lock == .locked ? "unkeep" : "keep"))")   // "Moat: keep"
                }
            }
            .rotationEffect(.degrees(tilt(pile.card)))
            .modifier(Dimmed(on: model.settings.blocked.contains(pile.card)))
    }

    /// The card's own picture, else one of its pile's, also a Knight's or Castle's (web `photoFor`).
    /// Not a related card's: a Prize does not borrow Tournament's picture, nor Madman Hermit's.
    private func picture(_ card: Card?) -> UIImage? {
        assets.thumb(pile.card)
            ?? model.data.pileMembers(pile.card).lazy.compactMap { assets.thumb($0) }.first
            ?? (pile.card == "Trash" ? assets.setupImage("trash") : nil)
    }

    /// The art of a photographed card: below its name banner, above its text box, inside its frame.
    /// A fixed share of the picture, so a photo with a wide border or taken askew is cut a little off.
    static func art(of photo: UIImage) -> UIImage {
        if let art = arts.object(forKey: photo) { return art }   // cut once, not on every redraw while scrolling
        guard let cg = photo.cgImage else { return photo }
        let w = Double(cg.width), h = Double(cg.height)
        let rect = CGRect(x: w * 0.075, y: h * 0.115, width: w * 0.85, height: h * 0.41).integral
        let art = cg.cropping(to: rect).map { UIImage(cgImage: $0) } ?? photo
        arts.setObject(art, forKey: photo)
        return art
    }
    private static let arts = NSCache<UIImage, UIImage>()

    private var lockSize: CGFloat { width < 130 ? 24 : 30 }

    private var name: String { pile.name.map { t($0) } ?? model.cardName(pile.card) }

    private var typeSizeOnCard: CGFloat { min(15.2, max(9.6, width * 0.115)) }

    private func typeLine(_ text: String) -> some View {
        Text(text)
            .font(.text(typeSizeOnCard, relativeTo: .caption).weight(.heavy))
            .minimumScaleFactor(0.2)
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.ink)
    }

    private func face(_ card: Card?, types: [String], height: CGFloat) -> some View {
        let band = Theme.band(types)
        let coin = min(32, max(20, width * 0.24))
        let room = card.map { CostCoin.width(of: $0, size: coin) + 5 } ?? 4
        // a type that would have to shrink a lot beside the cost stands above it, over the card's whole width (web `.ptype.long`)
        let longest = types.map { model.typeName($0).count }.max() ?? 0
        let word = CGFloat(longest) * 0.54 * typeSizeOnCard * 0.8   // its width at four fifths of its size
        let trailing = width - 2 * room < word && room > coin * 1.5 ? coin : room   // two badges: up to the count on the right
        let above = card != nil && width - room - trailing < word
        let shape = RoundedRectangle(cornerRadius: 6)
        // a single word cannot wrap away from the lock, so it shrinks; the largest text sizes keep their size
        let lockRoom = lock != .none && name.lineWords.count == 1 && !typeSize.isAccessibilitySize ? lockSize * 2 / 3 : 0
        return VStack(spacing: 0) {
            Group {
                if let twoLines = name.twoLines, !typeSize.isAccessibilitySize {
                    ViewThatFits(in: .horizontal) {
                        ZStack {   // as wide as its longer part: fits unless that part would break
                            Text(twoLines).fixedSize().frame(height: 0).hidden()
                            Text(name).lineLimit(2).frame(idealWidth: 1)
                        }
                        Text(twoLines).lineLimit(2)
                    }
                } else {
                    Text(name).lineLimit(min(2, name.lineWords.count))
                }
            }   // a long word shrinks, never breaks
                .font(.card(min(16.8, max(9.9, width * 0.125))))
                .minimumScaleFactor(0.3)
                .multilineTextAlignment(.center)
                .bandName(types)
                // clear of the lock on the top corner: a long name wraps instead of running under it
                .padding(.horizontal, max(3, width * 0.09, lockRoom))
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, minHeight: height * 0.18)
                .background(Stripes(colours: band, width: width / Double(band.count), top: 6))
            ZStack {
                // the type shows in the name band only (#33): the art stays cream, so three small piles a row stay calm
                if let photo = picture(card) {
                    // only the art of the player's own picture (its name and text are on the pile already),
                    // filling the art box; the box emblem small on the right; a tap shows the whole picture
                    // landscape cards keep the whole picture, kept to the top: their art sits differently
                    ArtCanvas(photo: wide ? photo : Self.art(of: photo), top: wide)
                        .overlay(alignment: .topTrailing) {
                            // a box photo has no symbol: it stays the small round emblem in the corner
                            if let box = model.data.boxID(of: pile.card), Emblem.symbol(box, assets) == nil {
                                Emblem(box: box, size: min(28, max(20, width * 0.22))).padding(4)
                            }
                        }
                } else if let box = model.data.boxID(of: pile.card) {
                    // on the pile's fixed cream; smaller on a low landscape card where the text needs the room
                    let share = wide && (typeSize > .large || width < 200) ? 0.28 : above ? (types.count > 2 ? 0.28 : 0.36) : 0.44
                    Emblem(box: box, size: width * share, tint: Theme.ink)
                        .opacity(0.9)
                } else {
                    let side = width * (above ? 0.4 : 0.62)
                    BaseSymbol(tag: pile.card).frame(width: side, height: side)
                        .frame(maxHeight: .infinity).clipped()   // a rare wide pile: kept inside its art box
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(hex: 0xE9DFC6))
            .overlay(alignment: .top) { Rectangle().fill(Theme.ink.opacity(0.35)).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.ink.opacity(0.35)).frame(height: 1) }
            // stops growing: the card has one size, and its sheet shows the types large
            // the types on one line with dashes; if that does not fit, one type a line without them (no dash starting a line)
            ViewThatFits(in: .horizontal) {
                typeLine(types.map(model.typeName).joined(separator: " – ")).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                typeLine(types.map(model.typeName).joined(separator: "\n"))
                    .lineLimit(max(1, types.count))   // a long type shrinks, never breaks
            }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                // as much room on both sides as the cost badge takes (coin, debt, potion), so the types stay centred beside it
                .padding(.leading, above ? 3 : room)
                .padding(.trailing, above ? 3 : trailing)
                .padding(.top, 4)
                .padding(.bottom, above ? coin + 3 : 4)
                .frame(maxWidth: .infinity, minHeight: height * 0.15)
                .overlay(alignment: above ? .bottomTrailing : .trailing) {
                    // the box's symbol on the right of the type line, as on a printed card's corner, off the art
                    // (owner and design review 2026-12-19); only over the player's own pictures, where the art is no emblem
                    // like the roof's sign: light box colour with a dark rim; centred in the line with room above and below
                    if picture(card) != nil, let box = model.data.boxID(of: pile.card), Emblem.symbol(box, assets) != nil {
                        Emblem(box: box, size: min(coin * 0.8, height * 0.12), wash: 0.6)
                            .padding(.trailing, above ? 20 : 6)   // under the types: beside the coin, clear of the count
                            .padding(.bottom, above ? 4 : 0)
                            .allowsHitTesting(false)
                    }
                }
                .layoutPriority(above ? 1 : 0)   // the art gives way, not the size of the types
        }
        .frame(width: width, height: height)
        // no clipping of the card: the paper is a rounded shape, the band rounds its own top corners and the picture
        // is cut in its canvas; a clip was drawn offscreen for each part of every card on every frame (iPhone 15, 2026-12-21)
        .background(shape.fill(Theme.paper))
        .overlay(alignment: .bottomLeading) {
            // the coin has one size
            if let card { CostCoin(card: card, size: coin).dynamicTypeSize(...DynamicTypeSize.xxxLarge).padding(2) }
        }
        // a tap counts on the card only (Bat opened Horn when a neighbour's art took the taps)
        .contentShape(shape)
        .overlay(shape.strokeBorder(Theme.ink, lineWidth: 1.5))
        .overlay { if lock == .locked { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.red, lineWidth: 3).padding(-3.5) } }
        .background {
            // the shadow falls from one plain card under the stack, not from the whole pile with its picture and
            // text: 25 piles redrawn cost far less (#79)
            let deep = pile.count > 1
            shape.fill(Theme.ink)
                .background(BakedShadow(corner: 6, opacity: 0.4, radius: deep ? 6 : 5, x: deep ? 9 : 3, y: deep ? 14 : 5))
                .offset(x: deep ? 6 : 0, y: deep ? 9 : 0)
            if deep {
                ForEach((1...6).reversed(), id: \.self) { step in
                    shape.fill(step.isMultiple(of: 2) ? Theme.ink : Color(hex: 0xEDE2C6))
                        .offset(x: Double(step), y: Double(step) * 1.5)
                }
            }
        }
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
    /// A long press on a pile just ended; the button's tap on release is then not a tap.
    static var held = false

    @ViewBuilder func body(content: Content) -> some View {
        if on {
            let kept = model.currentGame?.kingdom.locked.contains(card) == true
            content
                // a long press opens the fair's choice sheet, not the system's context menu; a tap still opens the card
                // simultaneous, so a slow drag still scrolls the table (#49); the pile's tap skips the release after it
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in PileMenu.held = true; open = true })
                .sensoryFeedback(.impact, trigger: open) { _, open in open }
                .onChange(of: open) { if !open { PileMenu.held = false } }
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
    @Environment(\.dynamicTypeSize) private var typeSize
    let pile: Pile
    let width: CGFloat

    var body: some View {
        let name = t(pile.name ?? pile.card)
        let photo = assets.setupImage(String(pile.card.dropFirst(5)))   // web `setupPhoto`: the player's picture of the mat
        VStack(spacing: 6) {
            WholeWords(photo == nil ? name : "")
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
            WholeWords(name).font(.card(13.6)).foregroundStyle(Color(hex: 0xFFF1D6)).shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
                .multilineTextAlignment(.center)
                .frame(width: typeSize.isAccessibilitySize ? width : nil)   // wraps under its mat
        }
        .rotationEffect(.degrees(tilt(pile.card)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name + (pile.count > 1 ? ", \(pile.count)" : ""))
    }
}

/// Tokens as a stack of gold coins (web `.tokpiece`).
struct TokenPiece: View {
    @Environment(\.dynamicTypeSize) private var typeSize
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
                    let label = label(key, name: name)
                    Text(label)
                        .font(.card(min(16, max(11.5, width * 0.12))))
                        .foregroundStyle(Theme.goldInk)
                        .multilineTextAlignment(.center)
                        .lineLimit(label.lineWords.count)
                        .minimumScaleFactor(0.3)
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
            // smaller rather than broken inside a word ("Schuldenmar-ker"): the first size whose longest word fits
            ViewThatFits(in: .horizontal) {
                ForEach([13.6, 12, 10.5], id: \.self) { size in nameLine(name, size: size) }
                if typeSize.isAccessibilitySize {
                    ForEach([DynamicTypeSize.accessibility2, .xxxLarge, .large], id: \.self) {
                        nameLine(name, size: 10.5).dynamicTypeSize(...$0)
                    }
                } else {
                    nameLine(name, size: 10.5, words: name.lineWords)   // broken at its hyphen
                }
                nameText(name, size: 10.5).lineLimit(name.lineWords.count).minimumScaleFactor(0.5)
                    .dynamicTypeSize(...DynamicTypeSize.large)
            }
        }
        .frame(width: width)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }

    /// The name under the token; its ideal width is that of its longest word, so a size where a word would break does not fit.
    private func nameLine(_ name: String, size: CGFloat, words: [String]? = nil) -> some View {
        let longest = (words ?? name.components(separatedBy: " ")).max { $0.count < $1.count } ?? name
        return ZStack {
            Text(longest).font(.card(size)).fixedSize().hidden()
            nameText(name, size: size)
                .frame(width: width)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func nameText(_ name: String, size: CGFloat) -> some View {
        Text(name).font(.card(size)).foregroundStyle(Color(hex: 0xFFF1D6)).shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
            .multilineTextAlignment(.center)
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
            context.draw(Text(value).font(Figures.fair(19)).foregroundColor(ink),
                         at: CGPoint(x: 20, y: 20 - 19 * Figures.fairDrop))
        case "vp":
            context.scaleBy(x: 40 / 44, y: 40 / 44)
            context.translateBy(x: 2, y: -1)   // the shield (4…36 × 4…42) in the middle of the square
            var shield = Path()
            shield.move(to: CGPoint(x: 4, y: 4))
            shield.addLine(to: CGPoint(x: 36, y: 4))
            shield.addLine(to: CGPoint(x: 36, y: 22))
            shield.addCurve(to: CGPoint(x: 20, y: 42), control1: CGPoint(x: 36, y: 32), control2: CGPoint(x: 28, y: 38))
            shield.addCurve(to: CGPoint(x: 4, y: 22), control1: CGPoint(x: 12, y: 38), control2: CGPoint(x: 4, y: 32))
            shield.closeSubpath()
            context.fill(shield, with: .color(colour))
            context.stroke(shield, with: .color(ink), lineWidth: 1.5)
            let size: CGFloat = value.count > 1 ? 15 : 19
            // a little above the shield's middle: its point carries little weight
            context.draw(Text(value).font(Figures.fair(size)).foregroundColor(.white),
                         at: CGPoint(x: 20, y: 21 - size * Figures.fairDrop))
        case "pot":
            // the same flask as beside the cost, in the token's 40 pt square
            let flask = FlaskShape().path(in: CGRect(x: 8, y: 3, width: 24, height: 35))
            context.fill(flask, with: .linearGradient(Gradient(colors: [Color(hex: 0x7FB2EA), colour, Color(hex: 0x23467C)]),
                                                      startPoint: CGPoint(x: 10, y: 10), endPoint: CGPoint(x: 30, y: 38)))
            context.stroke(flask, with: .color(ink), lineWidth: 1.5)
            context.fill(Path(roundedRect: CGRect(x: 15, y: 1, width: 10, height: 6), cornerRadius: 1.5), with: .color(Color(hex: 0x9A6A3E)))
            context.fill(Path(ellipseIn: CGRect(x: 12, y: 19, width: 6, height: 9)), with: .color(.white.opacity(0.45)))
        case "mat":
            context.fill(Path(roundedRect: CGRect(x: 3, y: 9, width: 34, height: 22), cornerRadius: 3), with: .color(Color(hex: 0xC9A56B)))
            context.stroke(Path(roundedRect: CGRect(x: 3, y: 9, width: 34, height: 22), cornerRadius: 3),
                with: .color(Theme.woodDark), lineWidth: 1.5)
        case "tok":
            context.translateBy(x: 0, y: -3)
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
            context.translateBy(x: 0, y: -4)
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

    /// The coin's gold, lit from the top left; also the sort button's coin.
    static func gold(size: Double) -> RadialGradient {
        RadialGradient(colors: [Color(hex: 0xFFE28A), Theme.gold, Color(hex: 0xC98E12)],
                       center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.6)
    }
    static let rim = Color(hex: 0xA8740C)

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
                Figures(text: card.c ?? "", size: size * 0.52, relativeTo: .subheadline)
                    .foregroundStyle(Theme.goldInk)
                    .frame(minWidth: size, minHeight: size)
                    .background(Circle().fill(Self.gold(size: size)))
                    // metal: a light sheen on the upper half and a rim lit from the top left
                    .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center))
                        .padding(size * 0.1))
                    .overlay(Circle().strokeBorder(LinearGradient(colors: [Color(hex: 0xFFF1B8), Color(hex: 0xA8740C)],
                                                                  startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2))
                    .background(BakedShadow(corner: size / 2, opacity: 0.25, radius: 1.5, y: 2))
            }
            if let debt = card.dc {
                Figures(text: "\(debt)", size: size * 0.52, relativeTo: .subheadline)
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Hexagon().fill(Color(hex: 0xB5462F)))
            }
            if card.p != nil { PotionFlask().frame(width: size * 0.66, height: size) }
        }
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
        Figures(text: "\(count)", size: 12.8, relativeTo: .caption)
            .foregroundStyle(Color(hex: 0xFFF3DF))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // a badge on a card of one size: larger it covers the card's types
            .frame(minWidth: 28, minHeight: 28)
            .background(Circle().fill(RadialGradient(colors: [Color(hex: 0x8A5E3C), Color(hex: 0x5A3B27)],
                                                     center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 20)))
            .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 2))
            .background(BakedShadow(corner: 14, opacity: 0.4, radius: 2.5, y: 3))
    }
}

/// A drop shadow of a known outline (a card's rounded rectangle, a coin's circle), drawn once by Core Animation into
/// a stretchable picture and laid behind the shape: it looks like SwiftUI's `.shadow`, which measures the outline from
/// the drawn content in an offscreen pass on every frame (owner's iPhone 15: about 190 a frame on the table, 2026-12-21).
/// A picture, not a UIView: one UIView per pile cost the main thread as much as it saved the GPU.
struct BakedShadow: View {
    var corner: CGFloat
    var opacity: Float
    var radius: CGFloat
    var x: CGFloat = 0
    var y: CGFloat = 0

    var body: some View {
        let baked = Self.baked(corner: corner, opacity: opacity, radius: radius)
        let inset = baked.margin + baked.corner
        Image(uiImage: baked.image)
            .resizable(capInsets: EdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset))
            .padding(-baked.margin)
            .offset(x: x, y: y)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    struct Baked {
        let image: UIImage
        let margin: CGFloat
        let corner: CGFloat
    }

    @MainActor private static var cache: [String: Baked] = [:]

    /// The shadow of a rounded square with this corner, with room around it for the blur; its middle stretches.
    @MainActor static func baked(corner: CGFloat, opacity: Float, radius: CGFloat) -> Baked {
        let corner = max(0, corner.rounded(.up)), key = "\(corner)|\(opacity)|\(radius)"
        if let hit = cache[key] { return hit }
        // the square is wide enough that the blur from one side doesn't reach the other: its edges fade as a whole card's do
        let margin = (radius * 3).rounded(.up), side = corner * 2 + margin * 2, canvas = side + margin * 2
        // drawn at 3x with a pixel scale of 1, so the shadow's offset and blur (which ignore the scaling) are in pixels;
        // the shape itself is drawn off the picture to the left and only its shadow is moved in: the picture holds the
        // shadow alone, so a shadow set lower never shows a dark core below the card (layer.render draws no shadows)
        let pixels: CGFloat = 3, format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: canvas * pixels, height: canvas * pixels), format: format)
        let drawn = renderer.image { context in
            let cg = context.cgContext, shift = canvas * pixels
            cg.setShadow(offset: CGSize(width: shift, height: 0), blur: radius * 2 * pixels,
                         color: UIColor.black.withAlphaComponent(CGFloat(opacity)).cgColor)
            cg.addPath(UIBezierPath(roundedRect: CGRect(x: margin * pixels - shift, y: margin * pixels, width: side * pixels,
                                                        height: side * pixels), cornerRadius: corner * pixels).cgPath)
            cg.setFillColor(UIColor.black.cgColor)
            cg.fillPath()
        }
        let image = drawn.cgImage.map { UIImage(cgImage: $0, scale: pixels, orientation: .up) } ?? drawn
        let baked = Baked(image: image, margin: margin, corner: corner)
        cache[key] = baked
        return baked
    }
}

/// A card's art: the picture filling the box, cut to it, drawn in one canvas. `.clipped()` on the picture made every
/// card's art an offscreen pass on every frame; a canvas cuts it while drawing, once.
private struct ArtCanvas: View {
    let photo: UIImage
    /// Landscape cards keep the top of the whole picture; others the middle of their art.
    let top: Bool

    var body: some View {
        Canvas { context, size in
            let scale = max(size.width / photo.size.width, size.height / photo.size.height)
            let drawn = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
            let origin = CGPoint(x: (size.width - drawn.width) / 2, y: top ? 0 : (size.height - drawn.height) / 2)
            context.clip(to: Path(CGRect(origin: .zero, size: size)))
            context.draw(Image(uiImage: photo), in: CGRect(origin: origin, size: drawn))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A blocked pile, dimmed as one card so the stack and shadow card under it do not show through; only then grouped,
/// since a group is drawn offscreen on every frame.
private struct Dimmed: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on { content.compositingGroup().opacity(0.4) } else { content }
    }
}


/// Alchemy's potion: a round-bottomed flask with a cork, filled blue, its rim gold like the coin beside it.
struct PotionFlask: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .top) {
                FlaskShape()
                    .fill(LinearGradient(colors: [Color(hex: 0x7FB2EA), Color(hex: 0x3F6FB0), Color(hex: 0x23467C)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    // the sheen on the bulb, lit from the top left like the coin
                    .overlay(alignment: .topLeading) {
                        Ellipse().fill(.white.opacity(0.5))
                            .frame(width: w * 0.22, height: h * 0.2)
                            .offset(x: w * 0.2, y: h * 0.48)
                    }
                    .overlay(FlaskShape().stroke(LinearGradient(colors: [Color(hex: 0xFFF1B8), Color(hex: 0xA8740C)],
                                                                startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5))
                // the cork
                RoundedRectangle(cornerRadius: w * 0.06)
                    .fill(Color(hex: 0x9A6A3E))
                    .frame(width: w * 0.42, height: h * 0.15)
            }
            .shadow(color: .black.opacity(0.25), radius: 1.5, y: 2)
        }
        .accessibilityHidden(true)
    }
}

/// The flask's outline: a short neck on a round bulb that fills the width.
struct FlaskShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width / 2, cx = rect.midX, cy = rect.maxY - r
        let neck = rect.width * 0.16   // half the neck's width
        let top = rect.minY + rect.height * 0.1
        let join = asin(neck / r)       // where the neck meets the bulb, from the top
        return Path { path in
            path.move(to: CGPoint(x: cx - neck, y: top))
            path.addLine(to: CGPoint(x: cx + neck, y: top))
            path.addLine(to: CGPoint(x: cx + neck, y: cy - r * cos(join)))
            path.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .radians(-.pi / 2 + join),
                        endAngle: .radians(3 * .pi / 2 - join), clockwise: false)
            path.closeSubpath()
        }
    }
}

import SwiftUI

/// A box's round coat of arms: the player's own picture for the box, else the box icon from the imported pictures,
/// else the emblem exported from the web app (`Emblems.xcassets`), like the web's `emblem()`.
/// Under `.boxSheets()` it is a button that opens the box sheet.
struct Emblem: View {
    let box: String
    var size: CGFloat = 40
    @Environment(Assets.self) private var assets: Assets?
    @Environment(AppModel.self) private var model: AppModel?
    @Environment(\.openBox) private var openBox

    var body: some View {
        if let openBox {
            Button { openBox(box) } label: { picture }
                .buttonStyle(.plain)
                .accessibilityLabel(model?.boxName(box) ?? box)
        } else {
            picture
        }
    }

    private var ring: CGFloat { max(1.5, size / 16) }

    private var picture: some View {
        Group {
            // a box photo, or an edition icon that is a photo too (no see-through parts, e.g. a picture of a card):
            // both fill the disc, so a row never mixes a zoomed-in picture with a whole card shrunk inside a ring
            // an icon drawn on a plain ground (a black paw on white) is no photo: it shows whole, on its own ground (#77)
            // the symbol alone, white with a dark edge, without a disc: readable on a card picture and on cream (owner)
            if let icon = assets?.icon(box: box), icon.isOpaque, assets?.image("box:\(box)") == nil, icon.plainGround != nil,
               let symbol = icon.symbol {
                Image(uiImage: symbol)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.06)
                    .frame(width: size, height: size)
                    .shadow(color: .black.opacity(0.9), radius: max(1, size / 30))
                    .shadow(color: .black.opacity(0.5), radius: max(2, size / 12))
            } else if let photo = assets?.image("box:\(box)") ?? assets?.icon(box: box).flatMap({ $0.isOpaque ? $0 : nil }) {
                // the same outer circle and gold ring as the icon disc below, so every emblem in a row is one size
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Theme.gold, lineWidth: ring))
            } else if let icon = assets?.icon(box: box) {
                // the box icon on a cream disc, as on the website
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.175)
                    .frame(width: size, height: size)   // the disc is the emblem's size, whatever the icon's shape
                    .background(Circle().fill(Color(hex: 0xFBF6E9)))
                    .overlay(Circle().strokeBorder(Theme.gold, lineWidth: ring))
            } else {
                Image("emblem-\(box)").resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension Emblem {
    /// Every box emblem that comes from the player's pictures, drawn as on the table, for the widget (PNG by box id).
    @MainActor static func forWidget(_ assets: Assets) -> [String: Data] {
        let boxes = Set(assets.keys.compactMap { key -> String? in
            let parts = key.split(separator: ":")
            return parts.count >= 2 && (parts[0] == "box" || parts[0] == "icon") ? String(parts[1]) : nil
        })
        var pictures: [String: Data] = [:]
        // only boxes the emblem really draws from a picture (not an unread edition or a stray backup name)
        for box in boxes where assets.image("box:\(box)") != nil || assets.icon(box: box) != nil {
            let renderer = ImageRenderer(content: Emblem(box: box, size: 56).environment(assets))   // the widget's size
            renderer.scale = 3
            if let png = renderer.uiImage?.pngData() { pictures[box] = png }
        }
        return pictures
    }
}

/// A market stall (web `.booth`): striped roof with scallops, two poles with pennants, a striped back wall
/// holding the moment, and a wooden counter with a red sign.
struct Booth<Content: View>: View {
    var sign: String?
    var wide = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
                .padding(.horizontal, 12)
                .padding(.top, 18)
                .frame(maxWidth: .infinity)
                .background(BackWall())
                .padding(.horizontal, 12)
                .zIndex(1)
            if let sign { Counter(sign: sign).padding(.horizontal, -2).zIndex(2) }
        }
        .padding(.top, 58)
        .background(alignment: .top) {
            HStack {
                Pole()
                Spacer()
                Pole()
            }
            .padding(.horizontal, 10)
            .padding(.top, 30)
        }
        .overlay(alignment: .top) { StallRoof() }
        .frame(maxWidth: wide ? 760 : 480)
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.bottom, 40)
    }
}

/// Roof, valance and pennants of a stall or the card table (web `.roof`, `.valance`, `.pflag`).
struct StallRoof: View {
    var body: some View {
        ZStack(alignment: .top) {
            Canvas { context, size in
                let inset = size.width * 0.03
                context.clip(to: Path { path in
                    path.addLines([CGPoint(x: inset, y: 0), CGPoint(x: size.width - inset, y: 0),
                                   CGPoint(x: size.width, y: size.height), CGPoint(x: 0, y: size.height)])
                })
                var x = 0.0
                var index = 0
                while x < size.width {
                    context.fill(Path(CGRect(x: x, y: 0, width: 30, height: size.height)),
                                 with: .color(index.isMultiple(of: 2) ? Theme.red : Theme.cream))
                    x += 30
                    index += 1
                }
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(stops: [.init(color: .black.opacity(0.12), location: 0), .init(color: .clear, location: 0.4),
                                     .init(color: .black.opacity(0.2), location: 1)]),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            }
            .frame(height: 40)
            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 3)
            Canvas { context, size in
                for (colour, start) in [(Theme.cream, 0.0), (Theme.red, 30.0)] {
                    var x = start
                    while x < size.width + 15 {
                        context.fill(Path(ellipseIn: CGRect(x: x - 14.5, y: -14.5, width: 29, height: 29)), with: .color(colour))
                        x += 60
                    }
                }
            }
            .frame(height: 16)
            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 4)
            .padding(.top, 39)
            HStack {
                Pennant(colour: Theme.gold)
                Spacer()
                Pennant(colour: Theme.blue)
            }
            .padding(.horizontal, 18)
            .offset(y: -22)
        }
        .padding(.horizontal, -6)
        .accessibilityHidden(true)
    }
}

/// A small flag on a stick above a roof corner.
struct Pennant: View {
    let colour: Color

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Theme.woodDark).frame(width: 3, height: 24)
            Path { path in path.addLines([.zero, CGPoint(x: 22, y: 6.5), CGPoint(x: 0, y: 13)]) }
                .fill(colour)
                .frame(width: 22, height: 13)
                .offset(x: 3)
        }
        .frame(width: 25, height: 24, alignment: .topLeading)
    }
}

/// A round wooden pole of a stall.
struct Pole: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(LinearGradient(stops: [.init(color: Theme.woodDark, location: 0), .init(color: Color(hex: 0x8A5E3C), location: 0.45),
                                         .init(color: Color(hex: 0x5A3B27), location: 1)], startPoint: .leading, endPoint: .trailing))
            .frame(width: 12)
    }
}

/// The striped cloth behind the moment (web `.boothin`).
struct BackWall: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            var x = 0.0
            var index = 0
            while x < size.width {
                context.fill(Path(CGRect(x: x, y: 0, width: 30, height: size.height)),
                             with: .color(Color(hex: index.isMultiple(of: 2) ? 0xE9DDBE : 0xD9C9A2)))
                x += 30
                index += 1
            }
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 60)), with: .linearGradient(
                Gradient(colors: [Color(hex: 0x140A04).opacity(0.35), .clear]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: 60)))
            if scheme == .dark {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x0C0E28).opacity(0.46)))
            }
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
        .overlay(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4).strokeBorder(Theme.woodDark.opacity(0.35), lineWidth: 2))
    }
}

/// Planked wood with grain, for the counter and the podium (web `.counter`).
struct Planks: View {
    var spacing = 18.0

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [Theme.woodLight, Theme.woodMid]), startPoint: .zero,
                             endPoint: CGPoint(x: 0, y: size.height)))
            var y = spacing
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1.5)),
                             with: .color(Color(hex: 0x281608).opacity(0.45)))
                y += spacing + 1.5
            }
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 3)), with: .color(Color(hex: 0xFFE6BE).opacity(0.25)))
        }
    }
}

/// The wooden counter with its red sign.
struct Counter: View {
    let sign: String

    var body: some View {
        Planks()
            .frame(height: 58)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .shadow(color: .black.opacity(0.35), radius: 9, y: 10)
            .overlay { Plaque(text: sign, size: 23) }
    }
}

/// A red sign with a gold edge, slightly askew (web `.counter span`, `.modechip`, `.modeplaque`).
struct Plaque: View {
    let text: String
    var size = 18.0

    var body: some View {
        Text(text)
            .font(.fair(size, relativeTo: .headline))
            .foregroundStyle(Theme.paleGold)
            .padding(.horizontal, 18)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 4).fill(Theme.red))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.gold, lineWidth: 2))
            .shadow(color: .black.opacity(0.4), radius: 2.5, y: 3)
            .rotationEffect(.degrees(-1.5))
    }
}

/// A burst of paper bits from the centre whenever `trigger` changes. Off with Reduce Motion.
struct Confetti: View {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flying = false
    @State private var bits: [Bit] = []

    struct Bit: Identifiable {
        let id: Int
        let colour: Color
        let dx: Double
        let dy: Double
        let spin: Double
    }

    var body: some View {
        ZStack {
            ForEach(bits) { bit in
                Rectangle()
                    .fill(bit.colour)
                    .frame(width: 7, height: 11)
                    .rotationEffect(.degrees(flying ? bit.spin : 0))
                    .offset(x: flying ? bit.dx : 0, y: flying ? bit.dy : 0)
                    .opacity(flying ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) {
            guard !reduceMotion else { return }
            let colours = [Theme.red, Theme.gold, Theme.green, Theme.blue, Theme.cream]
            bits = (0..<46).map { index in
                let angle = Double.random(in: 0..<(2 * .pi))
                let distance = Double.random(in: 120...260)
                return Bit(id: index, colour: colours[index % colours.count], dx: cos(angle) * distance,
                           dy: sin(angle) * distance - 40, spin: Double.random(in: -360...360))
            }
            flying = false
            withAnimation(.easeOut(duration: 1.3)) { flying = true }
        }
    }
}


extension UIImage {
    /// The colour of the whole outer ring of an 8 × 8 copy when it is one colour (an icon on a plain ground),
    /// else nil (a photo, also one with a thin frame: its edge cells mix frame and picture). Read once per image.
    @MainActor var plainGround: UIColor? {
        if let known = UIImage.grounds.object(forKey: self) { return known.color }
        let found = Self.edgeColor(self)
        UIImage.grounds.setObject(Ground(color: found), forKey: self)
        return found
    }

    /// A two-tone icon as its dark part alone, in white on transparency (#77). Made once per image.
    @MainActor var symbol: UIImage? {
        if let known = UIImage.symbols.object(forKey: self) { return known }
        guard let cg = cgImage else { return nil }
        let scale = min(1, 256 / Double(max(cg.width, cg.height)))
        let w = max(1, Int(Double(cg.width) * scale)), h = max(1, Int(Double(cg.height) * scale))
        var px = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in 0..<(w * h) {
            let level = (Int(px[i * 4]) + Int(px[i * 4 + 1]) + Int(px[i * 4 + 2])) / 3
            let alpha = UInt8(max(0, min(255, (230 - level) * 255 / 180)))   // dark → solid, the light ground → clear
            px[i * 4] = alpha; px[i * 4 + 1] = alpha; px[i * 4 + 2] = alpha; px[i * 4 + 3] = alpha   // white, premultiplied
        }
        guard let made = ctx.makeImage() else { return nil }
        let image = UIImage(cgImage: made)
        UIImage.symbols.setObject(image, forKey: self)
        return image
    }

    @MainActor private static let symbols = NSMapTable<UIImage, UIImage>.weakToStrongObjects()

    private final class Ground { let color: UIColor?; init(color: UIColor?) { self.color = color } }
    @MainActor private static let grounds = NSMapTable<UIImage, Ground>.weakToStrongObjects()

    /// The ground of a symbol drawn in two tones (a black paw on white), else nil for a photo. The symbol may touch
    /// the picture's edge (the box icons do), so the whole picture decides: nearly all of it is near-black or a light
    /// grey without colour, and the ground is its light part.
    private static func edgeColor(_ image: UIImage) -> UIColor? {
        let side = 24
        guard let cg = image.cgImage,
              let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let data = ctx.data else { return nil }
        let px = data.bindMemory(to: UInt8.self, capacity: side * side * 4)
        var plain = 0, light = 0
        var sum = [0, 0, 0]
        for cell in 0..<(side * side) {
            let rgb = (0..<3).map { Int(px[cell * 4 + $0]) }
            guard rgb.max()! - rgb.min()! < 40 else { continue }   // a colour: photo-like
            let level = rgb.reduce(0, +) / 3
            if level < 70 { plain += 1 } else if level > 190 {
                plain += 1; light += 1
                for c in 0..<3 { sum[c] += rgb[c] }
            }
        }
        guard plain * 100 >= side * side * 85, light * 100 >= side * side * 15 else { return nil }
        return UIColor(red: CGFloat(sum[0]) / CGFloat(light * 255), green: CGFloat(sum[1]) / CGFloat(light * 255),
                       blue: CGFloat(sum[2]) / CGFloat(light * 255), alpha: 1)
    }

    /// No alpha channel: a photo, not a cut-out symbol.
    var isOpaque: Bool {
        switch cgImage?.alphaInfo {
        case .none?, .noneSkipFirst?, .noneSkipLast?: true
        default: false
        }
    }
}

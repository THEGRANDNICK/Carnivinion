import Testing
import UIKit
@testable import Carnivinion

/// An edition icon on a plain ground (a black paw on white) shows whole; a photo fills the disc (#77).
@MainActor struct EmblemGroundTests {
    private func image(_ draw: (CGContext, CGRect) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        let rect = CGRect(x: 0, y: 0, width: 64, height: 64)
        return UIGraphicsImageRenderer(size: rect.size, format: format).image { draw($0.cgContext, rect) }
    }

    @Test func iconOnPlainGroundIsFound() {
        let paw = image { ctx, rect in
            ctx.setFillColor(UIColor.white.cgColor); ctx.fill(rect)
            ctx.setFillColor(UIColor.black.cgColor); ctx.fillEllipse(in: rect.insetBy(dx: 8, dy: 8))
        }
        #expect(paw.isOpaque)
        var white: CGFloat = 0
        paw.plainGround?.getWhite(&white, alpha: nil)
        #expect(paw.plainGround != nil && white > 0.9)
    }

    /// The real box icons touch their picture's edge (Intrigue's mask, the Base cards): still a symbol, shown whole.
    @Test func symbolTouchingTheEdgeIsStillPlain() {
        let mask = image { ctx, rect in
            ctx.setFillColor(UIColor.white.cgColor); ctx.fill(rect)
            ctx.setFillColor(UIColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: -4, y: 8, width: 72, height: 48))   // runs off the left and right edges
        }
        #expect(mask.plainGround != nil)
    }

    /// Shown without a disc: the symbol is solid, its white ground see-through (owner, #77).
    @Test func theSymbolKeepsOnlyTheDarkPart() throws {
        let paw = image { ctx, rect in
            ctx.setFillColor(UIColor.white.cgColor); ctx.fill(rect)
            ctx.setFillColor(UIColor.black.cgColor); ctx.fill(CGRect(x: 0, y: 0, width: 32, height: 64))
        }
        let symbol = try #require(paw.symbol?.cgImage)
        let w = symbol.width, h = symbol.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try #require(CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(symbol, in: CGRect(x: 0, y: 0, width: w, height: h))
        let left = (h / 2 * w + w / 4) * 4, right = (h / 2 * w + w * 3 / 4) * 4
        #expect(px[left + 3] == 255 && px[left] == 255)   // the black half: solid white
        #expect(px[right + 3] == 0)                       // the white ground: see-through
    }

    /// Thin lines (Empires' wreath) and a coloured symbol (Nocturne's yellow moon) on white are symbols too.
    @Test func thinAndColouredSymbolsOnWhiteArePlain() {
        let wreath = image { ctx, rect in
            ctx.setFillColor(UIColor.white.cgColor); ctx.fill(rect)
            ctx.setStrokeColor(UIColor.black.cgColor); ctx.setLineWidth(1.5)
            for i in 0..<12 { ctx.strokeEllipse(in: rect.insetBy(dx: CGFloat(4 + i * 2), dy: CGFloat(2 + i))) }
        }
        #expect(wreath.plainGround != nil)
        let moon = image { ctx, rect in
            ctx.setFillColor(UIColor.white.cgColor); ctx.fill(rect)
            ctx.setFillColor(UIColor.yellow.cgColor); ctx.fillEllipse(in: CGRect(x: 0, y: 4, width: 40, height: 56))
        }
        #expect(moon.plainGround != nil)
    }

    /// The shadow is part of the picture, around the symbol: drawn once, not by SwiftUI on every frame.
    @Test func theShadowIsBakedIn() throws {
        let paw = image { ctx, rect in
            ctx.setFillColor(UIColor.white.cgColor); ctx.fill(rect)
            ctx.setFillColor(UIColor.black.cgColor); ctx.fillEllipse(in: rect.insetBy(dx: 16, dy: 16))
        }
        let plain = try #require(paw.symbol)
        let shadowed = try #require(paw.shadowedSymbol)
        #expect(shadowed.size.width > plain.size.width)   // room for the shadow around it
        #expect(paw.shadowedSymbol === shadowed)            // made once
    }

    /// The roof and the card art show the shadowed symbol the way the app gets it: solid where the icon is black,
    /// clear where it is white (it came out inverted, a white block with a hole, when made from the symbol).
    @Test func theAppsShadowedSymbolIsNotInverted() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let assets = Assets(directory: root)
        let paw = image { ctx, rect in
            ctx.setFillColor(UIColor.white.cgColor); ctx.fill(rect)
            ctx.setFillColor(UIColor.black.cgColor); ctx.fillEllipse(in: rect.insetBy(dx: 16, dy: 16))
        }
        #expect(await assets.putPicture(try #require(paw.pngData()), for: "icon:menagerie:2"))
        let shadowed = try #require(Emblem.shadowedSymbol("menagerie", assets)?.cgImage)
        let w = shadowed.width, h = shadowed.height
        let ctx = try #require(CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(shadowed, in: CGRect(x: 0, y: 0, width: w, height: h))
        let px = try #require(ctx.data).bindMemory(to: UInt8.self, capacity: w * h * 4)
        #expect(px[(h / 2 * w + w / 2) * 4 + 3] > 240)   // the paw's middle: solid
        #expect(px[3] < 10)                                // a corner of the white ground: clear
    }

    /// A photo or card on a white ground has many tones: it stays a photo (the reviewer found covers that passed).
    @Test func aPhotoOnWhiteStaysAPhoto() {
        let token = image { ctx, rect in
            ctx.setFillColor(UIColor.white.cgColor); ctx.fill(rect)
            for i in 0..<8 {
                ctx.setFillColor(UIColor(hue: CGFloat(i) / 8, saturation: 0.7, brightness: 0.4 + CGFloat(i % 3) * 0.2, alpha: 1).cgColor)
                ctx.fill(CGRect(x: 14 + (i % 4) * 9, y: 18 + (i / 4) * 14, width: 9, height: 14))
            }
        }
        #expect(token.plainGround == nil)
    }

    @Test func photoHasNoPlainGround() {
        let photo = image { ctx, rect in
            ctx.setFillColor(UIColor.blue.cgColor); ctx.fill(rect)
            ctx.setFillColor(UIColor.green.cgColor); ctx.fill(CGRect(x: 32, y: 32, width: 32, height: 32))
            ctx.setFillColor(UIColor.red.cgColor); ctx.fill(CGRect(x: 0, y: 32, width: 32, height: 32))
        }
        #expect(photo.plainGround == nil)
    }

    /// A card picture with a thin black frame is still a photo: it keeps filling the disc (#72).
    @Test func framedPhotoHasNoPlainGround() {
        let card = image { ctx, rect in
            ctx.setFillColor(UIColor.black.cgColor); ctx.fill(rect)
            ctx.setFillColor(UIColor.orange.cgColor); ctx.fill(rect.insetBy(dx: 3, dy: 3))
            ctx.setFillColor(UIColor.purple.cgColor); ctx.fill(CGRect(x: 3, y: 3, width: 58, height: 20))
        }
        #expect(card.plainGround == nil)
    }
}

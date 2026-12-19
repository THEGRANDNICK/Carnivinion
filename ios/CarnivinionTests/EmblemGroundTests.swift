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
            ctx.fillEllipse(in: CGRect(x: -6, y: 4, width: 76, height: 56))   // runs off the left and right edges
        }
        #expect(mask.plainGround != nil)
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

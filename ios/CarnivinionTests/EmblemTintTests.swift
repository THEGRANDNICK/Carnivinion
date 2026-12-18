import SwiftUI
import Testing
@testable import Carnivinion

/// A ticked expansion glows in its emblem's colour (#30), read from the exported emblem, not the gold fallback.
@MainActor struct EmblemTintTests {
    private func rgb(_ box: String) -> (CGFloat, CGFloat, CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(EmblemTint.of(box)).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b)
    }

    @Test func seasideGlowsBlue() {
        let (r, _, b) = rgb("seaside")
        #expect(b > r + 0.2)
    }

    @Test func adventuresGlowsPink() {
        let (r, g, _) = rgb("adventures")
        #expect(r > g + 0.2)
    }
}

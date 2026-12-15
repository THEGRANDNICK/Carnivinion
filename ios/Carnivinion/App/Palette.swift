import SwiftUI

/// Role colours from docs/DESIGN.md section 5 (light and dark live in Assets.xcassets).
enum Palette {
    static let accent = Color("AccentColor")
    static let accentFill = Color("AccentFill")
    static let ground = Color("Ground")
    static let surface = Color("Surface")
    static let softFill = Color("SoftFill")
    static let line = Color("Line")
    static let trim = Color("Trim")
    static let text = Color("TextPrimary")
    static let textSecondary = Color("TextSecondary")
    static let good = Color("Good")
    static let warning = Color("Warning")
    static let danger = Color("Danger")
}

/// The one filled accent button of a screen, full width at the bottom.
struct PrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 42)
        }
        .buttonStyle(.borderedProminent)
        .tint(Palette.accentFill)
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }
}

/// Empty state: an outline icon, one sentence and, if there is one, the button to start.
struct EmptyState: View {
    let icon: String
    let text: String
    var actionTitle: String? = nil
    var action: () -> Void = {}

    var body: some View {
        ContentUnavailableView {
            Image(systemName: icon)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Palette.textSecondary)
                .accessibilityHidden(true)
        } description: {
            Text(text)
        } actions: {
            if let actionTitle {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
            }
        }
    }
}

/// Cost shown as a round coin, with debt and potion beside it.
struct CostBadge: View {
    let card: Card

    var body: some View {
        HStack(spacing: 2) {
            Text(card.c ?? "–")
                .font(.subheadline.weight(.bold).monospacedDigit())
                .frame(width: 30, height: 30)
                .background(Circle().fill(Palette.softFill))
            if let debt = card.dc {
                Text("\(debt)")
                    .font(.caption.weight(.bold))
                    .padding(4)
                    .background(Circle().fill(Palette.softFill))
            }
            if card.p != nil {
                Image(systemName: "flask")
                    .font(.caption)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

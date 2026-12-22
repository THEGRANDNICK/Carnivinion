import SwiftUI

private struct CardZoomKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

extension EnvironmentValues {
    /// Where the cards on the table grow from when tapped (#114); nil: the card view just slides up.
    var cardZoom: Namespace.ID? {
        get { self[CardZoomKey.self] }
        set { self[CardZoomKey.self] = newValue }
    }
}

/// Marks a card its card view grows out of and shrinks back into (iOS 18).
struct ZoomSource: ViewModifier {
    @Environment(\.cardZoom) private var zoom
    let key: String

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18, *), let zoom {
            content.matchedTransitionSource(id: key, in: zoom)
        } else {
            content
        }
    }
}

/// The card view's side of the zoom; a plain sheet on iOS 17 and with Reduce Motion.
struct ZoomTarget: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let key: String
    let zoom: Namespace.ID?

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18, *), let zoom, !reduceMotion {
            content.navigationTransition(.zoom(sourceID: key, in: zoom))
        } else {
            content
        }
    }
}

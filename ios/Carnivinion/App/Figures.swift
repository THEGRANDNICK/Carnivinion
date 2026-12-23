import CoreText
import SwiftUI

/// A number on a coin or badge. The fonts' own digits are old-style: 3, 5, 7 and 9 hang below the line and 0, 1 and 2 are
/// low, so no two sit alike in a circle. Here all have one height (web `lining-nums`) and sit in the middle.
struct Figures: View {
    let text: String
    @ScaledMetric private var size: CGFloat

    init(text: String, size: CGFloat, relativeTo style: Font.TextStyle) {
        self.text = text
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
    }

    var body: some View { Text(text).font(Self.font(UIFontDescriptor(name: "AlegreyaSans-ExtraBold", size: size))) }

    /// Grenze Gotisch for a drawing or badge of one size.
    static func fair(_ size: CGFloat) -> Font {
        let weight = 0x77676874   // the variable font's axis "wght"
        return font(UIFontDescriptor(name: "GrenzeGotisch-Regular", size: size)
            .addingAttributes([.init(rawValue: kCTFontVariationAttribute as String): [weight: 800]]))
    }

    /// How far below the middle of its line a digit of Grenze Gotisch sits, as a share of the size.
    static let fairDrop: CGFloat = 0.067

    private static func font(_ descriptor: UIFontDescriptor) -> Font {
        let features = [(kNumberCaseType, kUpperCaseNumbersSelector), (kNumberSpacingType, kProportionalNumbersSelector)]
        let lining = descriptor.addingAttributes([.featureSettings: features.map {
            [UIFontDescriptor.FeatureKey.type: $0.0, .selector: $0.1]
        }])
        return Font(UIFont(descriptor: lining, size: 0) as CTFont)   // 0: the descriptor's size
    }
}

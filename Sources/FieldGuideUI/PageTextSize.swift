import SwiftUI

/// A page's text in the size set on the iPhone or iPad, as the lists have it (#265). The stylesheet's sizes are for
/// the system's normal one.
enum PageTextSize {
    /// The style that brings the page's text to `size`, after the app's stylesheet; "" on the Mac, which has no such
    /// setting.
    static func style(for size: DynamicTypeSize) -> String {
        #if os(iOS)
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        let scaled = UIFontMetrics(forTextStyle: .body).scaledValue(for: 100, compatibleWith: traits)
        return style(percent: Int(scaled.rounded()))
        #else
        return style(percent: 100)
        #endif
    }

    /// At the largest sizes a single word can be wider than an iPhone. It breaks rather than widen the page, and a
    /// title whose longest word doesn't fit beside the art goes under it.
    static func style(percent: Int) -> String {
        guard percent != 100 else { return "" }
        return """
            :root{--text-scale:calc(\(percent) / 100)}
            body{overflow-wrap:break-word}
            .entry-header{flex-wrap:wrap}
            .entry-header>div{flex:1 1 min-content;min-width:0}
            """
    }
}

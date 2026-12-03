import FieldGuideKit
import SwiftUI

/// A category's icon: a system symbol, except Organized Play, which shows the Society emblem of the system shown.
struct CategoryIcon: View {
    let category: EntryCategory
    let system: GameSystem
    /// The emblem grows with the text, as the symbols do.
    @ScaledMetric(relativeTo: .body) private var emblemHeight: CGFloat = 20

    var body: some View {
        if let emblem = Self.emblem(of: category, in: system) {
            // Decorative: the row's title names it, and VoiceOver mustn't read the image's name.
            Image(decorative: emblem, bundle: .module)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(height: emblemHeight)
        } else {
            Image(systemName: category.symbol)
        }
    }

    /// The image name of the category's emblem; nil for a category shown with a system symbol. The emblems are PNGs
    /// in Resources, not an asset catalog: the Mac store build's `swift build` (Xcode 26) doesn't compile one.
    static func emblem(of category: EntryCategory, in system: GameSystem) -> String? {
        category == .organizedPlay ? "organized-play-\(system.rawValue)" : nil
    }
}

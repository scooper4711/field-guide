import FieldGuideKit
import SwiftUI

/// A category's icon: a system symbol, except Organized Play, which shows the Society emblem of the system shown.
struct CategoryIcon: View {
    let category: EntryCategory
    let system: GameSystem
    /// The emblem grows with the text, as the symbols do.
    @ScaledMetric(relativeTo: .body) private var emblemHeight: CGFloat = 20

    var body: some View {
        if let emblem = Self.emblem(of: category, in: system).flatMap(Self.image(named:)) {
            emblem
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: emblemHeight)
                // Decorative: the row's title names it.
                .accessibilityHidden(true)
        } else {
            Image(systemName: category.symbol)
        }
    }

    /// The image name of the category's emblem; nil for a category shown with a system symbol. The emblems are PNGs
    /// made by scripts/render-emblems.swift; it says why they aren't an asset catalog.
    static func emblem(of category: EntryCategory, in system: GameSystem) -> String? {
        category == .organizedPlay ? "organized-play-\(system.rawValue)" : nil
    }

    /// An image among the package's resources. `Image(_:bundle:)` won't do: on the Mac it looks only in asset catalogs.
    static func image(named name: String) -> Image? {
        #if os(macOS)
        Bundle.module.image(forResource: name).map { Image(nsImage: $0) }
        #else
        UIImage(named: name, in: .module, with: nil).map { Image(uiImage: $0) }
        #endif
    }
}

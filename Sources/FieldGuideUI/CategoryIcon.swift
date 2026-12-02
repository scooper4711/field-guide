import FieldGuideKit
import SwiftUI

/// A category's icon: a system symbol, except Organized Play, which shows the Society emblem of the system shown.
struct CategoryIcon: View {
    let category: EntryCategory
    let system: GameSystem

    var body: some View {
        if let emblem = Self.emblem(of: category, in: system) {
            Image(emblem, bundle: .module)
                .renderingMode(.template)
        } else {
            Image(systemName: category.symbol)
        }
    }

    /// The asset name of the category's emblem; nil for a category shown with a system symbol.
    static func emblem(of category: EntryCategory, in system: GameSystem) -> String? {
        category == .organizedPlay ? "organized-play-\(system.rawValue)" : nil
    }
}

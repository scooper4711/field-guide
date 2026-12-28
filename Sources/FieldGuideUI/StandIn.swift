import Bestiary
import CreatureIcons
import FieldGuideKit
import PaintedSkins
import SwiftUI

/// What a row shows for an entry without a picture: a creature's icon goes by its family, any other entry has its
/// category's.
enum StandIn: Hashable {
    case category(EntryCategory)
    case creature(CreatureFamily?)

    init(for entry: EntrySummary) {
        self = entry.category == .bestiary ? .creature(entry.creatureFamily) : .category(entry.category)
    }
}

struct StandInIcon: View {
    let standIn: StandIn
    /// Of a creature's icon, in a row's 40-point square.
    private static let size: CGFloat = 30

    var body: some View {
        switch standIn {
        case .category(let category): symbol(of: category)
        case .creature(let family):
            if let icon = CreatureIcon.image(for: family) {
                icon.resizable().scaledToFit().frame(width: Self.size, height: Self.size)
                    .skinInk(.secondary) { $0.foregroundStyle(.secondary) }
                    .accessibilityHidden(true)
            } else {
                symbol(of: .bestiary)
            }
        }
    }

    private func symbol(of category: EntryCategory) -> some View {
        Image(systemName: category.symbol).font(.title3).skinInk(.secondary) { $0.foregroundStyle(.secondary) }
    }
}

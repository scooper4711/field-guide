import FieldGuideKit

/// An entry's pages beside its overview: an ancestry's or class's Details from the rules journals, or a deity's
/// Lore from the user's sourcebooks.
enum EntryTab: CaseIterable, Identifiable {
    case overview
    case details
    case lore

    var id: Self { self }

    var title: String {
        switch self {
        case .overview: "Overview"
        case .details: "Details"
        case .lore: "Lore"
        }
    }
}

/// The tabs an entry's page has, and what each shows. A deity's Lore is its write-up from the user's sourcebooks,
/// or, for a deity the Paizo Blog published, Foundry's, moved off the overview.
struct PageTabs {
    let page: EntryPage
    /// The deity's lore from the user's sourcebooks, as HTML; nil when it has none.
    let bookLore: String?
    /// The ancestry's or class's lore from the user's book, as HTML, for its Details; nil for other entries.
    var detailsLore: String?

    var tabs: [EntryTab] {
        if !page.details.isEmpty { return [.overview, .details] }
        return lore == nil ? [] : [.overview, .lore]
    }

    func html(for tab: EntryTab) -> String {
        switch tab {
        case .details where !page.details.isEmpty: DetailsPage.inserting(detailsLore ?? "", into: page.details)
        case .lore: lore ?? page.html
        default: lore == nil ? page.html : PageDescription.removingSection(from: page.html)
        }
    }

    private var lore: String? {
        guard page.id.contains(".deities.") else { return nil }
        return bookLore ?? (page.lore.isEmpty ? nil : page.lore)
    }
}

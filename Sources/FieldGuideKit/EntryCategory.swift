import Foundation

/// The kinds of entry the app browses: the GM Screen and the Organized Play guides, Foundry's compendium browser
/// tabs, character options, then the rules journals that are categories of their own and the rest of the journals. The
/// places of the world aren't in the catalog: they come from the user's sourcebooks.
public enum EntryCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case gmScreen, organizedPlay
    case actions, bestiary, campaignFeatures, equipment, feats, hazards, spells
    case conditions, ancestries, heritages, backgrounds, classes, archetypes, deities, domains
    case world

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .campaignFeatures: "Campaign Features"
        case .gmScreen: "GM Screen"
        case .organizedPlay: "Organized Play"
        default: rawValue.prefix(1).uppercased() + rawValue.dropFirst()
        }
    }

    /// One entry's kind: "Condition", "Ancestry", "Deity".
    public var singularTitle: String {
        switch self {
        case .ancestries: "Ancestry"
        case .classes: "Class"
        case .deities: "Deity"
        case .world: "Place"
        case .bestiary: "Creature"
        case .gmScreen: "GM Screen"
        case .organizedPlay: "Organized Play"
        default: String(title.dropLast())
        }
    }

    /// An SF Symbol for the sidebar.
    public var symbol: String {
        switch self {
        case .gmScreen: "tablecells"
        case .organizedPlay: "person.3"
        case .actions: "figure.run"
        case .bestiary: "pawprint"
        case .campaignFeatures: "flag"
        case .equipment: "shield.lefthalf.filled"
        case .feats: "star"
        case .hazards: "exclamationmark.triangle"
        case .spells: "sparkles"
        case .conditions: "bandage"
        case .ancestries: "person.2"
        case .heritages: "person.crop.circle.badge.plus"
        case .backgrounds: "book.closed"
        case .classes: "graduationcap"
        case .archetypes: "person.crop.rectangle.stack"
        case .deities: "sun.max"
        case .domains: "circle.hexagongrid"
        case .world: "map"
        }
    }

    /// Whether entries have levels worth filtering and sorting by.
    public var hasLevels: Bool {
        switch self {
        case .gmScreen, .organizedPlay, .actions, .conditions, .ancestries, .heritages, .backgrounds, .classes,
             .deities, .archetypes, .domains, .world:
            false
        default: true
        }
    }

    /// How the list orders the sections it shows its entries under, or nil for a flat list: the Organized Play
    /// guides' parts read in guide order, the world's regions in their book's, the GM
    /// Screen's journal sections by title.
    public var sectionOrder: SectionOrder? {
        switch self {
        case .organizedPlay, .world: .catalog
        case .gmScreen: .title
        default: nil
        }
    }

    /// The category's own filters, after level, rarity, traits and source.
    public var facets: [Facet] {
        switch self {
        case .gmScreen, .organizedPlay, .world: [.section]
        case .actions: [.actionType]
        case .bestiary: [.size]
        case .campaignFeatures, .feats: [.featCategory]
        case .equipment: [.itemType]
        case .hazards: [.complexity]
        case .spells: [.rank, .spellKind, .tradition, .castingTime]
        default: []
        }
    }
}

/// How a list grouped by section orders its sections.
public enum SectionOrder: Sendable {
    /// In the order their first entries come in the catalog.
    case catalog
    /// By title; the entries without a section come last.
    case title
}

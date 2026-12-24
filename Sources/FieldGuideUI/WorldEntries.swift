import FieldGuideKit
import SourcebookLore

/// The places the user's sourcebooks describe, as entries for the list, the search and the links. They aren't in the
/// catalog: a place exists only once a book has given it text, and without any there is no World category.
struct WorldEntries: Equatable {
    var entries: [EntrySummary] = []
    /// Each place's page, by the entry's ID.
    var pages: [String: String] = [:]

    init() {}

    init(_ worldPages: [WorldPage]) {
        let ids = Set(worldPages.map(\.place.id))
        for page in worldPages {
            let place = page.place
            entries.append(EntrySummary(id: place.id, system: .pathfinder, category: .world, name: place.name,
                                        level: nil, subtitle: place.region ?? "Region", image: "",
                                        facets: [.section: [page.section], .source: [page.book]]))
            let region = place.region.map { Place(name: $0).id }
            pages[place.id] = page.html(regionID: region.flatMap { ids.contains($0) ? $0 : nil })
        }
    }
}

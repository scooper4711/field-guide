import FieldGuideKit
import Foundation
import Observation
import SourcebookLore

/// The app's state: the open catalog, the chosen system and category, the list's query and results, and the search
/// across every category.
@MainActor
@Observable
public final class CatalogStore {
    public private(set) var catalog: Catalog?
    public private(set) var errorMessage: String?
    public private(set) var categories: [EntryCategory] = []
    public private(set) var entries: [EntrySummary] = []
    public private(set) var results: [EntrySummary] = []
    public private(set) var options = FacetOptions(entries: [], facets: [])
    public private(set) var levelRange: ClosedRange<Int>?
    /// The matches of `globalQuery` in every category, grouped by category; empty while it has no text.
    public private(set) var globalResults: [GlobalSearch.Group] = []
    public let data: DataLocation
    @ObservationIgnored private var globalSearch: GlobalSearch?
    @ObservationIgnored private let textSearcher: TextSearcher
    @ObservationIgnored private var textSearch: Task<Void, Never>?

    public var system: GameSystem {
        didSet {
            guard system != oldValue else { return }
            UserDefaults.standard.set(system.rawValue, forKey: Self.systemKey)
            globalSearch = nil
            // The filters are the other system's, whose traits, sources and levels may not exist here; the search
            // text still applies.
            let search = EntryQuery(text: query.text, searchesText: query.searchesText)
            loadCategories()
            query = search
            searchEverything()
        }
    }

    public var category: EntryCategory? {
        didSet {
            guard category != oldValue else { return }
            UserDefaults.standard.set(category?.rawValue, forKey: Self.categoryKey)
            query = EntryQuery()
            loadEntries()
        }
    }

    public var query = EntryQuery() {
        didSet {
            guard query != oldValue else { return }
            let shown = results.count
            applyQuery()
            #if os(macOS)
            if results.count > shown || query.sort != oldValue.sort { listNumber += 1 }
            #endif
        }
    }

    /// Changes when the Mac's list has to be a new one: when a search or filter brings entries back, or the order
    /// changes. Moving the old list's few rows apart, it would make a view for every row that comes between them: most
    /// of a minute for the Bestiary (#307). A list that gets shorter stays, and so do its rows' pictures.
    public private(set) var listNumber = 0

    /// Entries from outside the catalog, listed and searched by name with its own: the custom creatures in the
    /// library the Tableside apps share (shared libraries R4.3).
    public var addedEntries: [EntrySummary] = [] {
        didSet {
            guard addedEntries != oldValue else { return }
            globalSearch = nil
            loadCategories()
            searchEverything()
        }
    }

    /// The search across every category: its text, and whether it searches the entries' text too.
    public var globalQuery = EntryQuery() {
        didSet { if globalQuery != oldValue { searchEverything() } }
    }

    static let systemKey = "system"
    static let categoryKey = "category"

    public init(data: DataLocation = .standard) {
        self.data = data
        textSearcher = TextSearcher(url: data.catalog)
        let defaults = UserDefaults.standard
        system = defaults.string(forKey: Self.systemKey).flatMap(GameSystem.init) ?? .pathfinder
        category = defaults.string(forKey: Self.categoryKey).flatMap(EntryCategory.init) ?? .spells
        do {
            catalog = try Catalog(url: data.catalog)
        } catch {
            errorMessage = "Opening the catalog failed: \(error). Run make import, then build the app again."
        }
        loadCategories()
    }

    /// The facets the current category filters by.
    public var facets: [Facet] {
        [.rarity, .traits, .source] + (category?.facets ?? [])
    }

    private func loadCategories() {
        let found = Set((try? catalog?.categories(in: system)) ?? []).union(added(in: system).map(\.category))
        categories = EntryCategory.allCases.filter(found.contains)
        if let category, categories.contains(category) {
            loadEntries()
        } else {
            category = categories.first
        }
    }

    private func loadEntries() {
        guard let catalog, let category else {
            entries = []
            applyQuery()
            return
        }
        entries = EntrySummary.merging(added(in: system, category: category),
                                       into: (try? catalog.summaries(of: category, in: system)) ?? [])
        options = FacetOptions(entries: entries, facets: [.rarity, .traits, .source] + category.facets)
        levelRange = category.hasLevels ? FacetOptions.levelRange(of: entries) : nil
        applyQuery()
    }

    private func applyQuery() {
        var matches: Set<String>?
        if query.searchesText, !query.text.isEmpty, let catalog, let category {
            let catalogMatches = (try? catalog.search(query.text, in: category, of: system)) ?? []
            matches = catalogMatches.union(namesMatching(query.text, in: added(in: system, category: category)))
        }
        results = query.apply(to: entries, textMatches: matches)
    }

    /// Names match at once; text matches come from `textSearcher`, and a newer search replaces one still running.
    private func searchEverything() {
        textSearch?.cancel()
        let text = globalQuery.text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, let search = loadedGlobalSearch() else {
            globalResults = []
            return
        }
        guard globalQuery.searchesText else {
            globalResults = search.byName(text)
            return
        }
        let system = system
        let addedMatches = namesMatching(text, in: added(in: system))
        textSearch = Task { [textSearcher] in
            // Added entries match by name, the best kind of match, so they come first rather than past the limit.
            let ids = addedMatches + (await textSearcher.rankedSearch(text, in: system))
            guard !Task.isCancelled else { return }
            globalResults = search.byIDs(ids)
        }
    }

    /// Every entry of the system, read when first searched.
    private func loadedGlobalSearch() -> GlobalSearch? {
        if globalSearch == nil, let entries = try? catalog?.summaries(in: system) {
            globalSearch = GlobalSearch(entries: EntrySummary.merging(added(in: system), into: entries))
        }
        return globalSearch
    }

    /// The deities, creatures, ancestries and classes of both systems, for reading their lore from the user's books.
    public func loreSubjects() -> LoreSubjects {
        let deities = summaries(of: .deities)
        return LoreSubjects(deityNames: Dictionary(deities.map { ($0.id, $0.name) }) { first, _ in first },
                            creatures: references(to: summaries(of: .bestiary)),
                            details: references(to: summaries(of: .ancestries) + summaries(of: .classes)))
    }

    private func summaries(of category: EntryCategory) -> [EntrySummary] {
        GameSystem.allCases.flatMap { (try? catalog?.summaries(of: category, in: $0)) ?? [] }
    }

    /// The entries with the book each is credited to; an entry without one is left out.
    private func references(to entries: [EntrySummary]) -> [EntryReference] {
        entries.compactMap { entry in
            entry.values(of: .source).first.map { EntryReference(id: entry.id, name: entry.name, credited: $0) }
        }
    }

    /// Shows the category an entry is listed in, its search and filters cleared if they hide it, so the entry can
    /// be chosen in the list; false when the entry is in no category.
    public func reveal(_ id: String) -> Bool {
        let added = addedEntries.first { $0.id == id }?.category
        guard let category = added ?? (try? catalog?.category(of: id)) ?? nil else { return false }
        self.category = category
        if !results.contains(where: { $0.id == id }) { query = EntryQuery() }
        return true
    }

    /// An entry's page; an added entry's is empty: the detail view writes a custom creature's from its stat block.
    public func page(_ id: String) -> EntryPage? {
        if let added = addedEntries.first(where: { $0.id == id }) {
            return EntryPage(id: id, name: added.name, system: added.system, html: "")
        }
        return try? catalog?.page(of: id)
    }

    /// An entry's level, whichever category it is in; nil when it has none.
    public func level(_ id: String) -> Int? {
        if let added = addedEntries.first(where: { $0.id == id }) { return added.level }
        return (try? catalog?.level(of: id)) ?? nil
    }

    private func added(in system: GameSystem, category: EntryCategory? = nil) -> [EntrySummary] {
        addedEntries.filter { $0.system == system && (category == nil || $0.category == category) }
    }

    /// The IDs of `entries` whose name has every word of `text`.
    private func namesMatching(_ text: String, in entries: [EntrySummary]) -> [String] {
        EntryQuery(text: text).apply(to: entries).map(\.id)
    }

    public func trait(_ slug: String, in system: GameSystem) -> EntryPage? {
        try? catalog?.trait(slug, in: system)
    }
}

/// Where the imported data lives: wherever `FIELD_GUIDE_DATA` points, else in the app bundle, else (for
/// `make run`) in the current folder's `Generated`.
public struct DataLocation: Sendable {
    public let folder: URL
    // Worked out once, with directory hints: `appendingPathComponent(_:)` asks the file system whether a path is a
    // folder, and the entry list asks for `images` once per row, thousands of times while iOS launches the app in
    // the background with its disk access throttled (#205).
    public let catalog: URL
    public let images: URL
    public let fonts: URL

    public init(folder: URL) {
        self.folder = folder
        catalog = folder.appendingPathComponent("catalog.sqlite", isDirectory: false)
        images = folder.appendingPathComponent("Images", isDirectory: true)
        fonts = folder.appendingPathComponent("Fonts", isDirectory: true)
    }

    public static var standard: DataLocation {
        if let path = ProcessInfo.processInfo.environment["FIELD_GUIDE_DATA"] {
            return DataLocation(folder: URL(fileURLWithPath: path))
        }
        if let bundled = Bundle.main.url(forResource: "Generated", withExtension: nil) {
            return DataLocation(folder: bundled)
        }
        return DataLocation(folder: URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Generated"))
    }

}

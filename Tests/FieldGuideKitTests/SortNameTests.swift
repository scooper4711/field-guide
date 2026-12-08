import Foundation
import Testing
@testable import FieldGuideKit

@Suite struct SortNameTests {
    /// Bestiary names as Foundry writes them, quoted ones among them, in the order they must sort.
    static let names = ["Aapoph Granitescale", "“Curly” Cultist", "\"Enlightened\" Div Worshipper", "Goblin",
                        "\"Lucky\" Lanks", "Lurker", "'Zombie' Flesh Golem (3-4)", "‘Zombie’ Hulk"]

    func entry(_ name: String, level: Int? = nil, rowID: Int = 0) -> EntrySummary {
        EntrySummary(id: "id\(rowID).\(name)", system: .pathfinder, category: .bestiary, name: name, level: level,
                     subtitle: "", image: "", facets: [:])
    }

    @Test func opensWithoutQuotesKeepingTheRest() {
        #expect(SortName.of("\"Lucky\" Lanks") == "Lucky\" Lanks")
        #expect(SortName.of("'‘“”’Zombie'") == "Zombie'")
        #expect(SortName.of("287's Ghost") == "287's Ghost")
        #expect(SortName.of("\"\"").isEmpty)
    }

    @Test func comparesAsTheFinderDoesWithoutOpeningQuotes() {
        #expect(SortName.precedes("Goblin", "\"Lucky\" Lanks"))
        #expect(!SortName.precedes("\"Lucky\" Lanks", "Goblin"))
        #expect(SortName.precedes("Item 2", "Item 10"))
    }

    @Test func theCatalogListsQuotedNamesAmongTheOthers() throws {
        let catalog = try Self.catalog(Self.names.reversed().map { ($0, "") })
        #expect(try catalog.summaries(of: .bestiary, in: .pathfinder).map(\.name) == Self.names)
    }

    @Test func aGuidesSortKeyStillPlacesIt() throws {
        let catalog = try Self.catalog([("Goblin", "Goblin"), ("Index", " 0 Index"), ("\"Lucky\" Lanks", "")])
        #expect(try catalog.summaries(of: .bestiary, in: .pathfinder).map(\.name)
            == ["Index", "Goblin", "\"Lucky\" Lanks"])
    }

    @Test func equallyRankedMatchesTieByNameWithoutQuotes() throws {
        let catalog = try Self.catalog([("\"Lucky\" Lanks", ""), ("Goblin", "")], text: "same words")
        let ids = try catalog.rankedSearch("same", in: .pathfinder)
        #expect(ids == ["bestiary.Goblin", "bestiary.\"Lucky\" Lanks"])
    }

    @Test func theLevelSortTiesByNameWithoutQuotes() {
        var query = EntryQuery()
        query.sort = .level
        let sorted = query.apply(to: [entry("\"Lucky\" Lanks", level: 1), entry("Goblin", level: 1),
                                      entry("Ogre", level: 0)])
        #expect(sorted.map(\.name) == ["Ogre", "Goblin", "\"Lucky\" Lanks"])
    }

    @Test func addedEntriesGoAmongTheOthersWithoutQuotes() {
        let merged = EntrySummary.merging([entry("\"Lucky\" Custom")], into: ["Goblin", "Ogre"].map { entry($0) })
        #expect(merged.map(\.name) == ["Goblin", "\"Lucky\" Custom", "Ogre"])
    }

    /// A catalog of bestiary entries given by name and sort key ("" sorts by name, as the import writes it), each with
    /// `text` to search.
    static func catalog(_ entries: [(name: String, sortKey: String)], text: String = "") throws -> Catalog {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite")
        let database = try SQLiteDatabase(url: url, readOnly: false)
        try database.execute("""
            CREATE TABLE entries (id TEXT PRIMARY KEY, system TEXT, category TEXT, name TEXT, level INTEGER,
                subtitle TEXT, image TEXT, facets TEXT, html TEXT, details TEXT, sort_name TEXT);
            CREATE VIRTUAL TABLE search USING fts5(name, text, tokenize = 'unicode61 remove_diacritics 2');
            """)
        for (index, entry) in entries.enumerated() {
            try database.query("INSERT INTO entries VALUES (?, 'pf2e', 'bestiary', ?, NULL, '', '', '{}', '', '', ?)",
                               [.text("bestiary.\(entry.name)"), .text(entry.name),
                                .text(entry.sortKey.isEmpty ? entry.name : entry.sortKey)])
            try database.query("INSERT INTO search (rowid, name, text) VALUES (?, ?, ?)",
                               [.integer(index + 1), .text(entry.name), .text(text)])
        }
        return try Catalog(url: url)
    }
}

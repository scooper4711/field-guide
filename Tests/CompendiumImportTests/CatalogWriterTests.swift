import Bestiary
import FieldGuideKit
import Foundation
import Testing
@testable import CompendiumImport

@Suite struct CatalogWriterTests {
    @Test func storesTheSchemaVersionForReadersOfTheCatalog() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("catalog.sqlite")
        try CatalogWriter.write([], traits: [], to: url)
        var version: Int?
        try SQLiteDatabase(url: url, readOnly: true).query("PRAGMA user_version") { version = $0.integer(0) }
        #expect(version == CatalogWriter.schemaVersion)
    }

    @Test func sortsAccentedNamesAmongTheirLetters() throws {
        // An accent first and one inside a word: both sorted after every Z before #150.
        let names = ["Zyss Serpentfolk", "Ōmukade", "Harpy", "Ogre", "Hārakasura", "Orc", "Harbinger"]
        let entries = try written(names.map { row($0) }).summaries(of: .bestiary, in: .pathfinder)
        #expect(entries.map(\.name) == ["Hārakasura", "Harbinger", "Harpy", "Ogre", "Ōmukade", "Orc",
                                        "Zyss Serpentfolk"])
    }

    /// A custom creature goes after the catalog's entries before it by name, so the catalog must agree on accents.
    @Test func placesACustomCreatureAfterAnAccentedNameAmongItsLetters() throws {
        let catalog = try written(["Zyss Serpentfolk", "Ōmukade", "Ogre", "Vampire"].map { row($0) })
            .summaries(of: .bestiary, in: .pathfinder)
        let valeros = EntrySummary(id: "custom.valeros", system: .pathfinder, category: .bestiary, name: "Valeros",
                                   level: 1, subtitle: "", image: "", facets: [:])
        let merged = EntrySummary.merging([valeros], into: catalog)
        #expect(merged.map(\.name) == ["Ogre", "Ōmukade", "Valeros", "Vampire", "Zyss Serpentfolk"])
    }

    @Test func keepsASortKeyButWithoutItsAccents() {
        var guide = row("Index")
        guide.sortKey = " 0 Índex"
        #expect(CatalogWriter.sortName(of: guide) == " 0 Index")
        #expect(CatalogWriter.sortName(of: row("Ōmukade")) == "Omukade")
    }

    /// The order is what the names mean: a reader takes the first it knows. By letters it would be the other way round.
    @Test func keepsACreaturesFamiliesFromNarrowToBroad() throws {
        var troll = row("Troll King")
        troll.facets[.creatureFamily] = CreatureFamily.names(forTraits: ["chaotic", "giant", "troll"])
        let entry = try #require(try written([troll]).summaries(of: .bestiary, in: .pathfinder).first)
        #expect(entry.values(of: .creatureFamily) == ["troll", "humanoid"])
        #expect(entry.creatureFamily == .troll)
    }

    private func row(_ name: String) -> EntryRow {
        EntryRow(id: name, system: .pathfinder, category: .bestiary, name: name, level: nil, subtitle: "", image: "",
                 facets: [:], html: "", text: "", traitSlugs: [])
    }

    /// A catalog holding `rows`, in a folder removed when the test process ends.
    private func written(_ rows: [EntryRow]) throws -> Catalog {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("catalog.sqlite")
        try CatalogWriter.write(rows, traits: [], to: url)
        return try Catalog(url: url)
    }

    /// The layout version 1 names. A change to the schema fails here until the version is looked at.
    @Test func theSchemaIsTheOneItsVersionNames() {
        #expect(CatalogWriter.schemaVersion == 1)
        #expect(CatalogWriter.schema == Self.schemaVersion1,
                "The schema changed: raise CatalogWriter.schemaVersion, update this copy and tell Lena")
    }

    private static let schemaVersion1 = """
        CREATE TABLE entries (
            id TEXT PRIMARY KEY, system TEXT NOT NULL, category TEXT NOT NULL, name TEXT NOT NULL,
            level INTEGER, subtitle TEXT NOT NULL, image TEXT NOT NULL, facets TEXT NOT NULL, html TEXT NOT NULL,
            details TEXT NOT NULL, sort_name TEXT NOT NULL
        );
        CREATE INDEX entries_by_category ON entries (system, category);
        CREATE VIRTUAL TABLE search USING fts5(name, text, tokenize = 'unicode61 remove_diacritics 2');
        CREATE TABLE traits (
            system TEXT NOT NULL, slug TEXT NOT NULL, label TEXT NOT NULL, html TEXT NOT NULL,
            PRIMARY KEY (system, slug)
        );
        """
}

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

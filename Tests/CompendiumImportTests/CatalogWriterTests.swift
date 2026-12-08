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
        #expect(CatalogWriter.schemaVersion == 1)
    }
}

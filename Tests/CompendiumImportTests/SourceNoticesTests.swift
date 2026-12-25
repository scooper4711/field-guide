import Foundation
import SourceAttribution
import Testing
@testable import CompendiumImport

/// The license notices name the books the entries come from.
@Suite struct SourceNoticesTests {
    @Test func theNoticesNameEveryBookTheEntriesComeFrom() throws {
        let imported = try Imported()
        defer { imported.repository.remove() }
        let licenses = imported.repository.output.appendingPathComponent("Licenses")
        let orc = try String(contentsOf: licenses.appendingPathComponent("ORC License.md"), encoding: .utf8)
        #expect(orc.contains("* Player Core © 2024, Paizo Inc.") && orc.contains("* Monster Core © 2024, Paizo Inc."))
        #expect(!orc.contains("Pathfinder Blog") && !orc.contains("Unused Book"))
        let ogl = try String(contentsOf: licenses.appendingPathComponent("Open Game License.md"), encoding: .utf8)
        #expect(ogl.contains("* Pathfinder Blog © 2024, Paizo Inc."))
    }

    @Test func aBookOnlyACreaturesItemsNameIsCreditedToo() throws {
        let imported = try Imported { $0.creatureBooks = ["Unused Book": 4] }
        defer { imported.repository.remove() }
        let file = imported.repository.output.appendingPathComponent("Licenses/ORC License.md")
        #expect(try String(contentsOf: file, encoding: .utf8).contains("* Unused Book © 2024, Paizo Inc."))
    }

    @Test func aBookTheCatalogLacksStopsTheImportBeforeTheCatalogIsWritten() throws {
        let repository = try FakeRepository()
        defer { repository.remove() }
        var options = ImportOptions(paths: repository.paths, output: repository.output,
                                    workFolder: repository.root.appendingPathComponent("work"))
        options.bookCredits = { try SourceCatalog(entries: FakeRepository.credits(except: "Monster Core")) }
        #expect {
            try CompendiumImporter(options: options).run()
        } throws: { error in
            guard case .unattributedSources(let problems) = error as? AttributionError else { return false }
            return problems.map(\.title) == ["Monster Core"]
        }
        let catalog = repository.output.appendingPathComponent("catalog.sqlite")
        #expect(!FileManager.default.fileExists(atPath: catalog.path))
    }

    @Test func theReportCountsTheEntriesThatNameNoBook() throws {
        let imported = try Imported()
        defer { imported.repository.remove() }
        let summaries = try #require(imported.report.withoutBook["Pathfinder GM Screen"])
        #expect(summaries > 0)
        #expect(imported.report.markdown.contains("## Entries that name no book\n\n- "))
        #expect(imported.report.markdown.contains("- Pathfinder GM Screen: \(summaries)"))
    }
}

extension FakeRepository {
    /// Credits for the books its documents name, and one none of them does.
    static func credits(except missing: String = "") -> [CatalogEntry] {
        let books: [(String, SourceLicense)] = [("Player Core", .orc), ("Monster Core", .orc), ("GM Core", .orc),
                                                ("Starfinder Player Core", .orc), ("Unused Book", .orc),
                                                ("Pathfinder Blog", .ogl)]
        return books.filter { $0.0 != missing }.map { title, license in
            var entry = CatalogEntry(title: title)
            entry.license = license
            entry.notice = "\(title) © 2024, Paizo Inc.; Author: Someone."
            return entry
        }
    }
}

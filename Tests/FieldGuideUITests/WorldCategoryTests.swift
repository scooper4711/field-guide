import FieldGuideKit
import Foundation
import SourcebookLore
import SourcebookLoreTestSupport
import Testing
@testable import FieldGuideUI

@Suite("The World category")
@MainActor
struct WorldCategoryTests {
    /// The sample's places, in its order.
    static let names = ["Old Cheliax", "Cheliax", "Nidal", "Saga Lands", "Varisia"]

    @Test("The sample's places become entries in the book's order, under their regions, with their pages")
    func readsTheSample() async throws {
        let (model, folder) = try SourcebookModelTests.emptyModel()
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(model.world == WorldEntries())
        await SourcebookModelTests.readTheSamples(into: model, folder: folder)
        let entries = model.world.entries
        #expect(entries.map(\.name) == Self.names)
        #expect(entries.map(\.subtitle) == ["Region", "Old Cheliax", "Old Cheliax", "Region", "Saga Lands"])
        #expect(entries.allSatisfy { $0.category == .world && $0.system == .pathfinder })
        for entry in entries {
            #expect(model.world.pages[entry.id]?.contains(SampleSourcebook.marker) == true, "\(entry.name)")
        }
        let varisia = try #require(model.world.pages["world.varisia"])
        #expect(varisia.contains("<h2>Placeholder History</h2>") && varisia.contains("<h2>Placeholder People</h2>"))
        #expect(!varisia.contains("Notices"))
        #expect(model.world.pages["world.saga-lands"]?.contains("<h4>Ipsum the Second</h4>") == true)
    }

    @Test("World exists only while there are places, only under Pathfinder, in the book's order with its pages")
    func category() throws {
        let store = try CatalogStoreTests.store()
        #expect(!store.categories.contains(.world))
        store.addedPages = ["world.zed": "<p>Zed's page</p>"]
        store.addedEntries = [Self.place("Zed"), Self.place("Alpha")]
        #expect(store.categories == [.bestiary, .world])
        #expect(store.reveal("world.zed") && store.category == .world)
        #expect(store.results.map(\.name) == ["Zed", "Alpha"])
        #expect(store.levelRange == nil)
        #expect(store.page("world.zed")?.html == "<p>Zed's page</p>")
        store.globalQuery = EntryQuery(text: "alph")
        #expect(store.globalResults.map(\.category) == [.world])
        store.addedEntries = []
        #expect(store.categories == [.bestiary] && store.category == .bestiary)
        #expect(!store.reveal("world.zed"))
        store.addedEntries = [Self.place("Zed")]
        store.system = .starfinder
        #expect(!store.categories.contains(.world))
    }

    @Test("A book of places counts them, is read once they are, and asks for its PDF when an older reader read them")
    func sourcebookRow() {
        let book = Sourcebook(title: "Test World", supplies: [.places])
        var row = SourcebookRow(book: book, counts: .init(places: 72), read: nil)
        #expect(row.supplies == "World lore: 72 places")
        #expect(!row.isRead)
        row.places = Self.record(version: 0)
        #expect(row.isRead && row.isReadElsewhere)
        row.wasLookedFor = true
        #expect(!row.needsItsPDF)
    }

    @Test("The World Guide is listed with its places")
    func worldGuide() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("World-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = SourcebookModel(store: try LoreStore(folder: folder))
        await model.refresh(addingNew: false, subjects: LoreSubjects())
        let row = try #require(model.rows.first { $0.book.title == "Pathfinder Lost Omens World Guide" })
        #expect(row.supplies == "World lore: 72 places")
        #expect(row.book.sku == "PZO9301E")
    }

    private static func place(_ name: String) -> EntrySummary {
        EntrySummary(id: Place(name: name).id, system: .pathfinder, category: .world, name: name, level: nil,
                     subtitle: "Region", image: "", facets: [.section: [name]])
    }

    private static func record(version: Int) -> BookPlaces {
        BookPlaces(title: "Test World", location: nil, sourceDigest: "", sourceDate: nil, readerVersion: version,
                   importedAt: Date(timeIntervalSince1970: 0), places: [:])
    }
}

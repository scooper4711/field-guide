import Foundation
import PDFKit
import SourcebookLoreTestSupport
import Testing
@testable import SourcebookLore

@Suite("Keeping what books say about places")
struct PlaceStoreTests {
    static let book = Sourcebook(title: "Test World", supplies: [.places])
    static let list = SourcebookList(books: [book])
    static let world = WorldPlaces(places: [book.title: PlaceFixture.places], styles: [book.title: PlaceFixture.style])

    let folder: URL
    var storeFolder: URL { folder.appendingPathComponent("Store") }
    var placeFile: URL { storeFolder.appendingPathComponent("places.json") }

    init() throws { folder = try LoreStoreTests.temporaryFolder() }

    func store(_ list: SourcebookList = list) throws -> LoreStore {
        try LoreStore(folder: storeFolder, list: list, worldPlaces: Self.world)
    }

    func writeBook() throws -> URL {
        let file = folder.appendingPathComponent("Test World.pdf")
        try #require(try PlaceDocumentTests.document().write(to: file))
        return file
    }

    @Test("A book of places is read once, and its places are kept apart from the lore")
    func readsOnce() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try writeBook()
        #expect(try await store().addFiles([file], subjects: LoreSubjects()) == ["Test World"])
        let reopened = try store()
        let kept = try #require(await reopened.places["Test World"])
        #expect(Set(kept.places.keys) == ["world.low-lands", "world.aland", "world.beland"])
        #expect(kept.readerVersion == PlaceReader.version && kept.sourceDigest.count == 64 && kept.location != nil)
        #expect(await reopened.books.isEmpty)
        #expect(try await reopened.addFiles([file], subjects: LoreSubjects()).isEmpty)
    }

    @Test("A book with lore and places gives both")
    func readsBoth() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let both = SourcebookList(books: [Sourcebook(title: "Test World", supplies: [.deityLore, .places])])
        let store = try store(both)
        #expect(try await store.addFiles([try writeBook()], subjects: LoreSubjects()) == ["Test World"])
        #expect(await store.books.count == 1)
        #expect(await store.places.count == 1)
    }

    @Test("An older reader's places are read again from the PDF the user chose; a newer one's are kept")
    func readsAgain() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await store().addFiles([try writeBook()], subjects: LoreSubjects())
        for (version, titles) in [(PlaceReader.version - 1, ["Test World"]), (PlaceReader.version + 1, [])] {
            var places = try JSONDecoder().decode([String: BookPlaces].self, from: Data(contentsOf: placeFile))
            places["Test World"]?.readerVersion = version
            try JSONEncoder().encode(places).write(to: placeFile)
            #expect(try await store().addNewFiles(subjects: LoreSubjects()) == titles)
        }
    }

    @Test("Another device's places keep this device's location of the same PDF")
    func mergesPlaces() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try store()
        _ = try await store.addFiles([try writeBook()], subjects: LoreSubjects())
        var newer = try #require(await store.places["Test World"]).shared
        #expect(try await store.merge([], places: [newer]).isEmpty)
        newer.readerVersion += 1
        #expect(try await store.merge([], places: [newer]) == ["Test World"])
        #expect(await store.places["Test World"]?.location != nil)
    }

    @Test("A file that can't be read is set aside, never written over", arguments: ["lore", "places"])
    func setsAside(name: String) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: storeFolder, withIntermediateDirectories: true)
        for broken in ["first", "second"] {
            try Data(broken.utf8).write(to: storeFolder.appendingPathComponent("\(name).json"))
            let store = try store()
            #expect(await store.books.isEmpty)
            #expect(await store.places.isEmpty)
            #expect(store.hasStartedOver)
        }
        #expect(try !store().hasStartedOver)
        let kept = try [1, 2].map { number in
            try String(contentsOf: storeFolder.appendingPathComponent("\(name)-unreadable-\(number).json"),
                       encoding: .utf8)
        }
        #expect(kept == ["first", "second"])
    }

    @Test("A store without places writes no file for them")
    func noPlaces() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try store()
        try await store.save()
        #expect(!FileManager.default.fileExists(atPath: placeFile.path))
    }

    @Test("The app ships the World Guide's 10 regions and 62 places, each with an ID of its own")
    func shippedList() throws {
        let places = try #require(WorldPlaces.bundled.places["Pathfinder Lost Omens World Guide"])
        #expect(places.filter(\.isRegion).count == 10 && places.count == 72)
        #expect(Set(places.map(\.id)).count == 72)
        #expect(places.first?.name == "Absalom and Starstone Isle" && places[1].region == places[0].name)
        #expect(Set(WorldPlaces.bundled.places.keys) == Set(PlaceStyle.bundled.keys))
    }
}

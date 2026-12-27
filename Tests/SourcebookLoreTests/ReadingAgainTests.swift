import Foundation
import Synchronization
import Testing
@testable import SourcebookLore

@Suite("Reading a book again after the reader changed")
struct ReadingAgainTests {
    typealias Books = LoreStoreTests

    /// A folder with a book, chosen by the user and read by the reader before this one.
    private struct Library {
        let folder = try! Books.temporaryFolder() // swiftlint:disable:this force_try
        var storeFolder: URL { folder.appendingPathComponent("Store") }
        let file: URL

        init() async throws {
            file = try Books.writeBook(named: "Test Gods.pdf", in: folder)
            _ = try await store().addFiles([file], subjects: Books.subjects)
            try change("readerVersion", to: BookReader.version - 1)
        }

        func store() throws -> LoreStore { try LoreStore(folder: storeFolder, list: Books.list) }

        /// Changes the book's stored record, as an older app or another device would have left it.
        func change(_ key: String, to value: Any?) throws {
            let url = storeFolder.appendingPathComponent("lore.json")
            var stored = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any] ?? [:]
            var books = stored["books"] as? [String: [String: Any]] ?? [:]
            books[Books.book.title]?[key] = value
            stored["books"] = books
            try JSONSerialization.data(withJSONObject: stored).write(to: url)
        }
    }

    @Test("A book the user chose is read again once, also after its PDF is renamed")
    func chosen() async throws {
        let library = try await Library()
        defer { try? FileManager.default.removeItem(at: library.folder) }
        try FileManager.default.moveItem(at: library.file, to: library.folder.appendingPathComponent("Renamed.pdf"))
        let store = try library.store()
        #expect(await store.books[Books.book.title]?.readerVersion == BookReader.version - 1)
        #expect(try await store.addNewFiles(subjects: Books.subjects) == [Books.book.title])
        #expect(await store.books[Books.book.title]?.readerVersion == BookReader.version)
        #expect(try await store.addNewFiles(subjects: Books.subjects).isEmpty)
    }

    @Test("A book is saved before it is reported, so closing the app midway loses only the one being read")
    func savedAtOnce() async throws {
        let library = try await Library()
        defer { try? FileManager.default.removeItem(at: library.folder) }
        let store = try library.store()
        let file = library.storeFolder.appendingPathComponent("lore.json")
        let saved = Mutex<[String]>([])
        await store.reportBooksRead { title in
            let books = (try? JSONDecoder().decode(LoreStore.Stored.self, from: Data(contentsOf: file)))?.books
            if books?[title]?.readerVersion == BookReader.version { saved.withLock { $0.append(title) } }
        }
        _ = try await store.addNewFiles(subjects: Books.subjects)
        #expect(saved.withLock { $0 } == [Books.book.title])
    }

    @Test("After the app closes midway, the next launch reads only the books that weren't done")
    func closedMidway() async throws {
        let folder = try Books.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let books = ["A Test Book", "B Test Book"].map { Sourcebook(title: $0, supplies: [.deityLore]) }
        let list = SourcebookList(books: books, deities: [:])
        let files = try books.map { try Books.writeBook(named: "\($0.title).pdf", in: folder) }
        let (first, second) = (folder.appendingPathComponent("First"), folder.appendingPathComponent("Second"))
        let store = try LoreStore(folder: first, list: list)
        await store.reportBooksRead { title in
            // What is on disk when the first book is done is all a closed app would leave.
            if title == books[0].title { try? FileManager.default.copyItem(at: first, to: second) }
        }
        #expect(try await store.addFiles(files, subjects: Books.subjects) == books.map(\.title))
        let reopened = try LoreStore(folder: second, list: list)
        #expect(await Array(reopened.books.keys) == [books[0].title])
        #expect(try await reopened.addFiles(files, subjects: Books.subjects) == [books[1].title])
    }

    @Test("A book that couldn't be saved is reported once it is")
    func savedLater() async throws {
        let library = try await Library()
        defer { try? FileManager.default.removeItem(at: library.folder) }
        let store = try library.store()
        let reported = Mutex<[String]>([])
        await store.reportBooksRead { title in reported.withLock { $0.append(title) } }
        try FileManager.default.removeItem(at: library.storeFolder)
        await #expect(throws: (any Error).self) { try await store.addNewFiles(subjects: Books.subjects) }
        #expect(reported.withLock { $0 }.isEmpty)
        try FileManager.default.createDirectory(at: library.storeFolder, withIntermediateDirectories: true)
        #expect(try await store.addNewFiles(subjects: Books.subjects).isEmpty)
        #expect(reported.withLock { $0 } == [Books.book.title])
    }

    @Test("A book whose PDF is gone keeps its lore")
    func gone() async throws {
        let library = try await Library()
        defer { try? FileManager.default.removeItem(at: library.folder) }
        try FileManager.default.removeItem(at: library.file)
        let store = try library.store()
        #expect(try await store.addNewFiles(subjects: Books.subjects).isEmpty)
        #expect(await store.lore(of: "id.abadar")?.lore.paragraphs.isEmpty == false)
    }

    @Test("An older edition isn't read over another device's newer one, but is over one read here",
          arguments: [true, false])
    func olderEdition(fromAnotherDevice: Bool) async throws {
        let library = try await Library()
        defer { try? FileManager.default.removeItem(at: library.folder) }
        if fromAnotherDevice { try library.change("location", to: nil) }
        try library.change("sourceDate", to: Date.now.addingTimeInterval(86_400).timeIntervalSinceReferenceDate)
        try library.change("sourceDigest", to: "newer")
        let store = try library.store()
        let read = try await store.addFiles([library.file], subjects: Books.subjects)
        #expect(read == (fromAnotherDevice ? [] : [Books.book.title]))
        #expect(await (store.books[Books.book.title]?.sourceDigest == "newer") == fromAnotherDevice)
    }
}

import Foundation
import Observation
import SourcebookLore
import SourcebookLoreTestSupport
import Synchronization
import Testing
@testable import FieldGuideUI

@Suite("What the app shows while sourcebooks are read")
@MainActor
struct SourcebookReadingTests {
    typealias Fixture = SourcebookModelTests
    typealias Sample = SourcebookModelTests.Sample

    @Test("At launch the stored lore shows while books are read")
    func launches() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Sourcebooks-\(UUID())")
        let books = folder.appendingPathComponent("Books")
        try FileManager.default.createDirectory(at: books, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func write(_ title: String, _ words: String) {
            let pdf = PDFFixture(pages: [[PDFFixture.text("Abadar", at: 80, 700, font: PDFFixture.bold, size: 34),
                                          PDFFixture.text(words, at: 80, 660)]])
            #expect(pdf.document()?.write(to: books.appendingPathComponent("\(title).pdf")) == true)
        }
        let list = SourcebookList(books: [Fixture.book, Fixture.supplement],
                                  deities: ["id.abadar": LoreSources(prose: Fixture.book.title)])
        write(Fixture.book.title, "Abadar keeps the First Vault.")
        let storeFolder = folder.appendingPathComponent("Store")
        _ = try await LoreStore(folder: storeFolder, list: list).importFolder(books, subjects: Fixture.subjects)
        write(Fixture.supplement.title, "A new book.")

        let store = try LoreStore(folder: storeFolder, list: list)
        let model = SourcebookModel(store: store, list: list)
        let shown = Mutex<[String]>([])
        await store.reportBooksRead { _ in
            // The model waits for the store here, so the main actor is free.
            let lore = DispatchQueue.main.sync { MainActor.assumeIsolated { model.lore(of: "id.abadar") } }
            shown.withLock { $0 = lore?.lore.paragraphs ?? [] }
        }
        await model.launch(subjects: Fixture.subjects, containerIdentifier: "")
        #expect(shown.withLock { $0 } == ["Abadar keeps the First Vault."])
        #expect(model.books.count == 2 && model.progress == nil)
        #expect(model.message == "Processed Web Supplement.")
    }

    @Test("An open page learns that its lore has arrived", arguments: [
        { $0.lore(of: Sample.pathfinderAbadar) != nil }, { $0.creatureLore(of: Sample.warrior.id) != nil },
        { $0.detailsHTML(of: Sample.fighter.id) != nil }
    ] as [@MainActor @Sendable (SourcebookModel) -> Bool])
    func openPages(hasLore: @MainActor @Sendable (SourcebookModel) -> Bool) async throws {
        let (model, folder) = try Fixture.emptyModel()
        defer { try? FileManager.default.removeItem(at: folder) }
        let isToldOfChanges = Mutex(false)
        let before = withObservationTracking { hasLore(model) } onChange: { isToldOfChanges.withLock { $0 = true } }
        await Fixture.readTheSamples(into: model, folder: folder)
        #expect(!before && hasLore(model) && isToldOfChanges.withLock { $0 })
    }

    @Test("A book an older reader read asks for its PDF once it was looked for and not found, until it is added again")
    func pdfNotFound() async throws {
        let (first, folder) = try Fixture.emptyModel()
        defer { try? FileManager.default.removeItem(at: folder) }
        await Fixture.readTheSamples(into: first, folder: folder)
        let storeFolder = folder.appendingPathComponent("Store")
        try makeOutdated(storeFolder.appendingPathComponent("lore.json"))
        let titles = first.list.books.map(\.title)
        let moved = folder.appendingPathComponent("\(titles[0]).pdf")
        let elsewhere = try Data(contentsOf: moved)
        try FileManager.default.removeItem(at: moved)

        let model = SourcebookModel(store: try LoreStore(folder: storeFolder, list: first.list), list: first.list)
        func asking() -> [String] { model.rows.filter(\.needsItsPDF).map(\.book.title) }
        await model.refresh(subjects: Sample.subjects)
        #expect(model.books.count == titles.count && asking().isEmpty)
        // Books that were just read again never ask, not even while the model waits for the store.
        let end = Flag()
        Task { await model.launch(subjects: Sample.subjects, containerIdentifier: ""); end.isSet = true }
        var asked = Set<[String]>()
        while !end.isSet { asked.insert(asking()); await Task.yield() }
        #expect(asked.isSubset(of: [[], [titles[0]]]) && asking() == [titles[0]])
        try elsewhere.write(to: moved)
        await model.addFiles([moved], subjects: Sample.subjects)
        #expect(asking().isEmpty)
    }

    @Test("The progress names the book being read and counts the ones after it")
    func namesTheBook() async throws {
        let (first, folder) = try Fixture.emptyModel()
        defer { try? FileManager.default.removeItem(at: folder) }
        await Fixture.readTheSamples(into: first, folder: folder)
        let storeFolder = folder.appendingPathComponent("Store")
        func readings(of files: [URL]?) async throws -> [LoreStore.Reading] {
            let store = try LoreStore(folder: storeFolder, list: first.list)
            let readings = Readings()
            await store.reportReading { reading in readings.all.withLock { $0.append(reading) } }
            if let files {
                _ = try await store.addFiles(files, subjects: Sample.subjects)
            } else {
                _ = try await store.addNewFiles(subjects: Sample.subjects)
            }
            return readings.all.withLock { $0 }
        }
        let titles = first.list.books.map(\.title)
        let files = titles.map { folder.appendingPathComponent("\($0).pdf") }
        #expect(try await readings(of: files).isEmpty)

        try makeOutdated(storeFolder.appendingPathComponent("lore.json"))
        let again = try await readings(of: nil)
        #expect(Set(again.map(\.title)) == Set(titles))
        #expect(again.map(\.waiting) == Array((0..<titles.count).reversed()))

        // A PDF that is gone isn't waited for once its turn is over.
        try makeOutdated(storeFolder.appendingPathComponent("lore.json"))
        let (gone, there) = (try #require(titles.min()), try #require(titles.max()))
        try FileManager.default.removeItem(at: folder.appendingPathComponent("\(gone).pdf"))
        #expect(try await readings(of: nil).last == .init(title: there, waiting: 0))
        try makeOutdated(storeFolder.appendingPathComponent("lore.json"))
        let chosen = [gone, there].map { folder.appendingPathComponent("\($0).pdf") }
        #expect(try await readings(of: chosen) == [.init(title: there, waiting: 0)])
    }

    @Test("The progress leaves out the count for the last book")
    func wordsTheProgress() {
        #expect(SourcebookModel.message(for: .init(title: "Book", waiting: 2)) == "Processing Book, 2 more to go…")
        #expect(SourcebookModel.message(for: .init(title: "Book", waiting: 0)) == "Processing Book…")
    }

    private final class Readings: Sendable { let all = Mutex<[LoreStore.Reading]>([]) }

    private final class Flag { var isSet = false }

    /// Changes the stored books as if the reader before this one had read them.
    private func makeOutdated(_ file: URL) throws {
        let stored = try String(contentsOf: file, encoding: .utf8)
        let (now, before) = ("\"readerVersion\":\(BookReader.version)", "\"readerVersion\":\(BookReader.version - 1)")
        try #require(stored.contains(now))
        try stored.replacingOccurrences(of: now, with: before).write(to: file, atomically: true, encoding: .utf8)
    }

    @Test("A PDF added while others are read has its turn, and the progress lasts until the last is done")
    func overlappingReadings() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Sourcebooks-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let books = (10..<40).map { Sourcebook(title: "Test Book \($0)", supplies: [.deityLore]) }
        let list = SourcebookList(books: books, deities: [:])
        let files = try books.map { book in
            let file = folder.appendingPathComponent("\(book.title).pdf")
            let pdf = PDFFixture(pages: [[PDFFixture.text("Nothing", at: 80, 700)]])
            try #require(pdf.document()?.write(to: file) == true)
            return file
        }
        let store = try LoreStore(folder: folder.appendingPathComponent("Store"), list: list)
        // Each book waits for the main actor, so the model gets its turns between the books on a busy Mac too.
        await store.reportBooksRead { _ in DispatchQueue.main.sync {} }
        let model = SourcebookModel(store: store, list: list)
        let many = Task { await model.addFiles(Array(files.dropFirst()), subjects: LoreSubjects()) }
        while model.progress == nil, model.books.isEmpty { await Task.yield() }
        try #require(model.progress != nil, "All \(model.books.count) books were read before the test had its turn")
        await model.addFiles([files[0]], subjects: LoreSubjects())
        await model.refresh(subjects: LoreSubjects())
        #expect(model.books[books[0].title] != nil)
        // Both had their turn between the many books, which are still being read.
        #expect((1..<books.count).contains(model.books.count) && model.progress != nil)
        await many.value
        #expect(model.books.count == books.count && model.progress == nil)
    }
}

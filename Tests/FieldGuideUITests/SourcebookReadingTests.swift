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
            shown.withLock { $0 = lore?.paragraphs ?? [] }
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

    @Test("The progress, which disables the buttons, lasts until the last of several readings is done")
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
        while model.progress == nil { await Task.yield() }
        await model.addFiles([files[0]], subjects: LoreSubjects())
        await model.refresh(subjects: LoreSubjects())
        // Both had their turn between the many books, which are still being read.
        #expect((1..<books.count).contains(model.books.count) && model.progress != nil)
        await many.value
        #expect(model.books.count == books.count && model.progress == nil)
    }
}

import Foundation
import Testing
@testable import SourcebookLore

/// The books named under the lore they gave.
@Suite struct SourcedLoreTests {
    static let table = Sourcebook(title: "Table Supplement", supplies: [.deityLore])
    static let writeups = Sourcebook(title: "Gods & Temples", supplies: [.deityLore])
    static let old = Sourcebook(title: "Old Gods", supplies: [.deityLore], isLegacy: true)
    static let edicts = [StatLine(label: "Edicts", text: "keep the lamp lit")]
    static let intercession = Intercession(introduction: [], effects: [StatLine(label: "Minor Boon", text: "Luck.")])

    @Test(arguments: [
        ([], ""),
        (["Gods & Temples"], "<footer class=\"source\">From Gods &amp; Temples</footer>"),
        (["A", "B", "A"], "<footer class=\"source\">From A and B</footer>"),
        (["A", "B", "C"], "<footer class=\"source\">From A, B, and C</footer>")
    ])
    func endsWithEachBookOnce(books: [String], footer: String) {
        let lore = CreatureLore(paragraphs: ["Prose."])
        #expect(SourcedLore(lore, from: books).html == lore.html + footer)
    }

    @Test func namesTheBooksOfADeitysStatLinesAndWriteUpInThePagesOrder() async throws {
        let lore = try await Self.lore(sources: LoreSources(stats: Self.table.title, prose: Self.writeups.title,
                                                            intercession: Self.writeups.title), in: [
            Self.table: DeityLore(statLines: Self.edicts),
            Self.writeups: DeityLore(paragraphs: ["Prose."], intercession: Self.intercession)
        ])
        #expect(lore.books == [Self.table.title, Self.writeups.title])
    }

    @Test func leavesABookToTheNoteThatNamesIt() async throws {
        let sources = LoreSources(stats: Self.table.title, prose: Self.writeups.title, intercession: Self.old.title)
        let lore = try await Self.lore(sources: sources, in: [
            Self.table: DeityLore(statLines: Self.edicts), Self.writeups: DeityLore(paragraphs: ["Prose."]),
            Self.old: DeityLore(intercession: Self.intercession)
        ])
        #expect(lore.lore.intercessionNote?.hasPrefix("Intercession from Old Gods,") == true)
        #expect(lore.books == [Self.table.title, Self.writeups.title])
    }

    @Test func leavesOutABookThatHasNotBeenReadOrShowsNothing() async throws {
        let sources = LoreSources(stats: Self.table.title, prose: Self.writeups.title)
        let unread = try await Self.lore(sources: sources, in: [Self.writeups: DeityLore(paragraphs: ["Prose."])])
        #expect(unread.books == [Self.writeups.title])
        let rulesOnly = DeityLore(statLines: [StatLine(label: "Favored Weapon", text: "crossbow")])
        let hidden = try await Self.lore(sources: sources, in: [
            Self.table: rulesOnly, Self.writeups: DeityLore(paragraphs: ["Prose."])
        ])
        #expect(hidden.books == [Self.writeups.title])
    }

    /// What a store holding `books` gives a deity with `sources`.
    private static func lore(sources: LoreSources,
                             in books: [Sourcebook: DeityLore]) async throws -> SourcedLore<DeityLore> {
        let folder = try LoreStoreTests.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let list = SourcebookList(books: [table, writeups, old], deities: ["id.ostrel": sources])
        let store = try LoreStore(folder: folder, list: list)
        _ = try await store.merge(books.map { book, lore in
            BookLore(title: book.title, location: nil, sourceDigest: book.title, sourceDate: nil,
                     readerVersion: BookReader.version, importedAt: Date(), deities: ["id.ostrel": lore])
        })
        return try #require(await store.lore(of: "id.ostrel"))
    }
}

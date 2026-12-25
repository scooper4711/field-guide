import FieldGuideKit
import Foundation
import SourceAttribution

/// The books the imported entries and creatures come from, and the license notices that credit them.
struct SourceNotices {
    /// How many entries and battle card creatures come from each book.
    private(set) var books = SourceTally()
    /// How many entries of each category name no book, such as archetype pages: no notice can credit one for them.
    private(set) var withoutBook: [String: Int] = [:]

    /// `creatureBooks` adds what the entries' own books miss: an item a creature carries can come from another book.
    init(rows: [EntryRow], creatureBooks: [String: Int] = [:]) {
        for (title, count) in creatureBooks.sorted(by: { $0.key < $1.key }) { books.add(title, count: count) }
        for row in rows {
            let titles = row.facets[.source, default: []]
            titles.forEach { books.add($0) }
            if titles.isEmpty { withoutBook["\(row.system.title) \(row.category.title)", default: 0] += 1 }
        }
    }

    /// Writes the ORC and OGL notices naming every book into the output's `Licenses`, which About lists. Fails with
    /// every book the catalog can't credit.
    func write(to output: URL, catalog: SourceCatalog) throws {
        try NoticeWriter.write(for: books, catalog: catalog, to: output.appendingPathComponent("Licenses"))
    }
}

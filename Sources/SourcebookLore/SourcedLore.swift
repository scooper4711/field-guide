import Foundation

/// Lore a page shows, written as HTML.
public protocol ShownLore: Sendable {
    var html: String { get }
}

extension DeityLore: ShownLore {}
extension CreatureLore: ShownLore {}
extension DetailsLore: ShownLore {}

/// What the user's books give an entry, with the books it was read from, to name them under it. Made when a page asks:
/// the stored and synced records keep each book's lore under its title already.
public struct SourcedLore<Lore: ShownLore>: Sendable {
    public let lore: Lore
    /// The books' titles, each once, in the order the page shows what they gave.
    public let books: [String]

    init(_ lore: Lore, from books: [String]) {
        self.lore = lore
        self.books = books.uniqued()
    }

    /// The lore, then the books it is from, as an entry's page ends with its own.
    public var html: String { lore.html + source }

    private var source: String {
        guard !books.isEmpty else { return "" }
        let titles = books.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        return "<footer class=\"source\">From \(HTMLText.escape(titles))</footer>"
    }
}

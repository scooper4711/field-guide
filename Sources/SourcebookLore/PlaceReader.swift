import ArtExtraction
import CoreGraphics
import Foundation
import PDFKit

/// Reads what a book such as Lost Omens: World Guide says about places. Each place is found by its bookmark's title,
/// never by its position; one whose bookmark or title is missing gets nothing, rather than a neighbor's text.
public struct PlaceReader {
    /// Raised when the rules for reading places change, so books are read again for them.
    public static let version = 1

    public let places: [Place]
    public let style: PlaceStyle

    public init(places: [Place], style: PlaceStyle) {
        self.places = places
        self.style = style
    }

    /// What the book says about each place it describes, by the place's ID.
    public func lore(in document: PDFDocument) -> [String: PlaceLore] {
        let pages = (0..<document.pageCount).compactMap { index in
            document.page(at: index).map { PlacePage($0, index: index, style: style) }
        }
        guard pages.count == document.pageCount else { return [:] }
        return lore(in: PlaceBook(pages: pages, bookmarks: PlaceBookmark.all(in: document), style: style))
    }

    /// The book's places, read from `document`, the PDF at `file`.
    func read(_ book: Sourcebook, from document: PDFDocument, file: URL) throws -> BookPlaces {
        BookPlaces(title: book.title, location: try? FileReference(file), sourceDigest: try BookReader.digest(of: file),
                   sourceDate: BookReader.date(of: document), readerVersion: Self.version, importedAt: Date(),
                   places: lore(in: document))
    }

    func lore(in book: PlaceBook) -> [String: PlaceLore] {
        places.reduce(into: [:]) { result, place in
            let lore = place.isRegion ? book.region(place.name, places: names(in: place)) : book.nation(place.name)
            if let lore, !lore.isEmpty { result[place.id] = lore }
        }
    }

    private func names(in region: Place) -> [String] {
        places.filter { $0.region == region.name }.map(\.name)
    }
}

/// A bookmark of a PDF: its title, as a match key, and the page it points to.
struct PlaceBookmark: Equatable {
    let key: String
    let page: Int

    /// The document's bookmarks at every depth, in order.
    static func all(in document: PDFDocument) -> [PlaceBookmark] {
        document.outlineRoot.map { children(of: $0, in: document) } ?? []
    }

    private static func children(of outline: PDFOutline, in document: PDFDocument) -> [PlaceBookmark] {
        (0..<outline.numberOfChildren).compactMap(outline.child(at:)).flatMap { child in
            let page = child.destination?.page.map(document.index(for:)).flatMap { $0 == NSNotFound ? nil : $0 }
            let bookmark = page.map { PlaceBookmark(key: TextRepair.matchKey(child.label ?? ""), page: $0) }
            return (bookmark.map { [$0] } ?? []) + children(of: child, in: document)
        }
    }
}

/// A book's pages and bookmarks, and where each place's text starts and ends in them.
struct PlaceBook {
    /// A line of the book's prose, or where one would be.
    private struct Position: Comparable {
        let page: Int
        var line = 0

        static func < (first: Position, second: Position) -> Bool {
            (first.page, first.line) < (second.page, second.line)
        }
    }

    let pages: [PlacePage]
    let bookmarks: [PlaceBookmark]
    let style: PlaceStyle

    /// The nation's text, from its title to the next bookmark's; nil when the book has no such bookmark, or no such
    /// title on its page.
    func nation(_ name: String) -> PlaceLore? {
        let key = TextRepair.matchKey(name)
        for index in bookmarks.indices where bookmarks[index].key == key {
            guard let title = titlePosition(of: bookmarks[index]) else { continue }
            let start = Position(page: title.page, line: title.line + 1)
            return PlaceLore(page: pages[title.page].label, sections: sections(from: start, to: end(after: index)))
        }
        return nil
    }

    /// The region's introduction, from its bookmark to the next one's title, and the sidebars on its and its places'
    /// pages; nil when the book has no such bookmark.
    func region(_ name: String, places: [String]) -> PlaceLore? {
        guard let index = bookmarks.firstIndex(where: { $0.key == TextRepair.matchKey(name) }) else { return nil }
        let start = Position(page: bookmarks[index].page)
        let prose = pages[start.page...].firstIndex { !$0.prose.isEmpty } ?? start.page
        let reader = PlaceSidebarReader(style: style)
        return PlaceLore(page: pages[prose].label, sections: sections(from: start, to: end(after: index)),
                         sidebars: reader.sidebars(on: pages[pageRange(ofRegionAt: index, places: places)]))
    }

    /// The pages from the region's bookmark to the one that follows its last place's.
    private func pageRange(ofRegionAt index: Int, places: [String]) -> Range<Int> {
        let keys = Set(places.map(TextRepair.matchKey))
        let run = bookmarks.indices.dropFirst(index + 1).prefix { keys.contains(bookmarks[$0].key) }
        let last = run.last ?? index
        let next = last + 1 < bookmarks.count ? bookmarks[last + 1].page : pages.count
        let start = bookmarks[index].page
        return start..<max(start, next, bookmarks[last].page + 1)
    }

    /// Where the text of the bookmark at `index` ends: at the next one's title, or at the top of its page when the
    /// title isn't there, so text may be missed but another place's is never taken.
    private func end(after index: Int) -> Position {
        guard index + 1 < bookmarks.count else { return Position(page: pages.count) }
        return titlePosition(of: bookmarks[index + 1]) ?? Position(page: bookmarks[index + 1].page)
    }

    private func titlePosition(of bookmark: PlaceBookmark) -> Position? {
        pages[bookmark.page].prose.firstIndex { line in
            style.kind(of: line) == .title && TextRepair.matchKey(line.text) == bookmark.key
        }.map { Position(page: bookmark.page, line: $0) }
    }

    /// The sections between two positions, without stat blocks: from a stat block's heading, the text is its rules up
    /// to the next heading.
    private func sections(from start: Position, to end: Position) -> [DetailsSection] {
        guard start < end else { return [] }
        var text = PlaceText()
        var isInRules = false
        for page in start.page..<min(end.page + 1, pages.count) {
            let lines = pages[page].prose
            let first = page == start.page ? start.line : 0
            let last = page == end.page ? end.line : lines.count
            for line in lines[first..<last] {
                switch style.kind(of: line) {
                case .section:
                    text.open(line.text, at: line)
                    isInRules = false
                case .rules: isInRules = true
                case .text where !isInRules: text.add(line, on: page)
                default: break
                }
            }
        }
        return text.sections { lines in
            ParagraphReader(lines: lines, bodySize: lines.first?.size ?? 0).paragraphs().map { .init($0) }
        }
    }
}

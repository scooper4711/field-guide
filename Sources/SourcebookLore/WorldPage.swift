import Foundation

/// A place as the app shows it: what one of the user's books says about it, on one page.
public struct WorldPage: Equatable, Sendable {
    public let place: Place
    let lore: PlaceLore
    /// The title of the book the text comes from.
    public let book: String
    /// A region's places that have a page too.
    var places: [Place] = []

    /// The region the place is listed under; a region is listed under its own name, before its places.
    public var section: String { place.region ?? place.name }

    /// The page's body: the place's name and region, the book's sections, a region's places as links and the sidebars
    /// printed beside them, then where in the book it is.
    public func html(regionID: String?) -> String {
        """
        <header class="entry-header"><div><h1>\(HTMLText.escape(place.name))</h1>\
        <p class="subtitle">\(subtitle(regionID: regionID))</p></div></header>\
        <section class="description journal">\(lore.sections.map { $0.html(headingLevel: 2) }.joined())\
        \(placeLinks)\(lore.sidebars.map(Self.html(of:)).joined())\
        <p class="note"><em>From \(HTMLText.escape(book)), page \(HTMLText.escape(lore.page)).</em></p></section>
        """
    }

    private func subtitle(regionID: String?) -> String {
        guard let region = place.region else { return "Region" }
        return regionID.map { Self.link(to: $0, named: region) } ?? HTMLText.escape(region)
    }

    private var placeLinks: String {
        guard !places.isEmpty else { return "" }
        return "<h2>Places</h2><ul>" + places.map { "<li>\(Self.link(to: $0.id, named: $0.name))</li>" }.joined()
            + "</ul>"
    }

    /// A sidebar has a page of its own, since it can be printed beside any of the region's places.
    private static func html(of sidebar: PlaceSidebar) -> String {
        "<aside><h3>\(HTMLText.escape(sidebar.heading))</h3>"
            + sidebar.sections.map { $0.html(headingLevel: 4) }.joined()
            + "<p class=\"note\"><em>Page \(HTMLText.escape(sidebar.page))</em></p></aside>"
    }

    private static func link(to id: String, named name: String) -> String {
        "<a href=\"entry:\(id)\">\(HTMLText.escape(name))</a>"
    }
}

extension WorldPlaces {
    /// A page for each place the user's books give text, in the books' order, each region before its places. A place
    /// that a book of the user's and the sample describe has the book's text. One this version of the app has no name
    /// for, from a later version on another device, is left out.
    public func pages(from books: [String: BookPlaces]) -> [WorldPage] {
        let titles = places.keys.filter { books[$0] != nil }.sorted {
            (SourcebookList.isSample($0) ? 1 : 0, $0) < (SourcebookList.isSample($1) ? 1 : 0, $1)
        }
        var pages: [WorldPage] = []
        var ids: Set<String> = []
        for title in titles {
            for place in places[title] ?? [] {
                guard let lore = books[title]?.places[place.id], !lore.isEmpty, ids.insert(place.id).inserted
                else { continue }
                pages.append(WorldPage(place: place, lore: lore, book: title))
            }
        }
        for index in pages.indices where pages[index].place.isRegion {
            pages[index].places = pages.map(\.place).filter { $0.region == pages[index].place.name }
        }
        return pages
    }
}

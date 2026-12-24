import Foundation
import Testing
@testable import SourcebookLore

@Suite("The places' pages")
struct WorldPageTests {
    static let (first, second) = ("Test Atlas", "Test World")
    static let sample = SourcebookList.pathfinderSample.title
    static let (region, aland, beland) = (Place(name: "Low Lands"), Place(name: "Aland", region: "Low Lands"),
                                          Place(name: "Béland", region: "Low Lands"))
    static let world = WorldPlaces(places: [first: [Place(name: "High Lands")], second: [region, beland, aland],
                                            sample: [region, aland]], styles: [:])

    static func lore(_ text: String) -> PlaceLore {
        PlaceLore(page: "12", sections: [DetailsSection(paragraphs: [.init(text)])])
    }

    static func book(_ title: String, _ places: [Place: PlaceLore]) -> BookPlaces {
        BookPlaces(title: title, location: nil, sourceDigest: title, sourceDate: nil, readerVersion: 1,
                   importedAt: Date(timeIntervalSince1970: 0),
                   places: Dictionary(uniqueKeysWithValues: places.map { ($0.key.id, $0.value) }))
    }

    static func pages(_ books: BookPlaces...) -> [WorldPage] {
        world.pages(from: Dictionary(uniqueKeysWithValues: books.map { ($0.title, $0) }))
    }

    @Test("Pages come in the book's order, and only for places it gives text")
    func order() {
        let unknown = Place(name: "Of a Later Version")
        let pages = Self.pages(Self.book(Self.second, [Self.aland: Self.lore("A"), Self.beland: Self.lore("B"),
                                                       Self.region: PlaceLore(page: "1"), unknown: Self.lore("U")]))
        #expect(pages.map(\.place) == [Self.beland, Self.aland])
        #expect(pages.map(\.section) == ["Low Lands", "Low Lands"])
        #expect(Self.pages().isEmpty)
    }

    @Test("A real book's text wins over the sample's, which fills in the rest")
    func realBookWins() throws {
        let pages = Self.pages(Self.book(Self.sample, [Self.region: Self.lore("S"), Self.aland: Self.lore("S")]),
                               Self.book(Self.second, [Self.aland: Self.lore("Real")]))
        #expect(pages.map(\.place) == [Self.aland, Self.region])
        #expect(pages.map(\.book) == [Self.second, Self.sample])
        #expect(pages.last?.places == [Self.aland])
    }

    @Test("A nation's page links to its region, and escapes what the book says")
    func nation() throws {
        var lore = Self.lore("Salt & <iron>")
        lore.sections.append(DetailsSection(heading: "People", paragraphs: [.init("Many.")]))
        let page = try #require(Self.pages(Self.book(Self.second, [Self.aland: lore])).first)
        let html = page.html(regionID: Self.region.id)
        #expect(html.contains("<h1>Aland</h1>"))
        #expect(html.contains("<p class=\"subtitle\"><a href=\"entry:world.low-lands\">Low Lands</a></p>"))
        #expect(html.contains("<p>Salt &amp; &lt;iron&gt;</p><h2>People</h2><p>Many.</p>"))
        #expect(html.contains("From Test World, page 12."))
        #expect(!html.contains("<h2>Places</h2>"))
        #expect(page.html(regionID: nil).contains("<p class=\"subtitle\">Low Lands</p>"))
    }

    @Test("A region's page has its introduction, its places as links, then its sidebars with their own pages")
    func regionPage() throws {
        var lore = Self.lore("Intro")
        lore.sidebars = [PlaceSidebar(heading: "Notable Figures", page: "14", sections: [
            DetailsSection(heading: "A. Person", paragraphs: [.init("Rules.")])
        ])]
        let page = try #require(Self.pages(Self.book(Self.second, [Self.region: lore, Self.beland: Self.lore("B")]))
            .first)
        let html = page.html(regionID: nil)
        #expect(html.contains("<p class=\"subtitle\">Region</p>"))
        let order = ["<p>Intro</p>", "<a href=\"entry:world.beland\">Béland</a>", "<aside><h3>Notable Figures</h3>",
                     "<h4>A. Person</h4><p>Rules.</p>", "Page 14", "From Test World, page 12."]
        let positions = order.compactMap { html.range(of: $0)?.lowerBound }
        #expect(positions.count == order.count && positions == positions.sorted())
        #expect(!html.contains("Aland"))
    }

    @Test("Every place in the shipped list has a book that supplies it and an ID of its own in that book")
    func bundledList() {
        let suppliers = Set(SourcebookList.bundled.books.filter { $0.supplies.contains(.places) }.map(\.title))
        #expect(suppliers == Set(WorldPlaces.bundled.places.keys))
        #expect(suppliers.isSubset(of: WorldPlaces.bundled.styles.keys))
        for places in WorldPlaces.bundled.places.values {
            #expect(Set(places.map(\.id)).count == places.count)
            #expect(Set(places.compactMap(\.region)).isSubset(of: places.filter(\.isRegion).map(\.name)))
        }
    }
}

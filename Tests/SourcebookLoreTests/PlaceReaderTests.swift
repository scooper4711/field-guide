import Foundation
import PDFKit
import SourcebookLoreTestSupport
import Testing
@testable import SourcebookLore

@Suite struct PlaceReaderTests {
    static func text(_ lore: PlaceLore?) -> String {
        (lore?.sections ?? []).flatMap(\.paragraphs).map(\.text).joined(separator: "\n")
    }

    @Test func readsANationFromItsTitleToTheNextOne() throws {
        let lore = PlaceFixture.lore()
        let aland = try #require(lore["world.aland"])
        #expect(aland.page == "2")
        #expect(aland.sections.map(\.heading) == ["", "The Old Harbor"])
        // The page's end cut a sentence, which is whole again.
        #expect(aland.sections[0].paragraphs
            == [.init("\(PlaceFixture.full("Aland")) goes on \(PlaceFixture.full("North")).")])
        #expect(aland.sections[1].paragraphs == [.init("\(PlaceFixture.full("Ships")) sail.")])
        #expect(aland.sidebars.isEmpty)
    }

    @Test func tellsPlacesOnOnePageApart() {
        let lore = PlaceFixture.lore()
        #expect(Self.text(lore["world.beland"]) == "\(PlaceFixture.full("Béland")).")
        #expect(Self.text(lore["world.celand"])
            == "\(PlaceFixture.full("Celand")).\n\(PlaceFixture.full("Celand again")).")
    }

    @Test func readsARegionsIntroductionPastItsMap() throws {
        let region = try #require(PlaceFixture.lore()["world.low-lands"])
        #expect(region.page == "2")
        #expect(region.sections == [DetailsSection(paragraphs: [.init("\(PlaceFixture.full("Region")) ends.")])])
    }

    @Test func aMissingBookmarkLeavesThePlaceEmpty() {
        let lore = PlaceFixture.lore(bookmarks: PlaceFixture.bookmarks.filter { $0.title != "Béland" })
        #expect(lore["world.beland"] == nil)
        #expect(lore["world.celand"] != nil)
    }

    @Test func aBookmarkOnAnotherPageTakesNoNeighborsText() {
        let moved = PlaceFixture.bookmarks.map { $0.title == "Béland" ? ("Béland", 3) : $0 }
        let lore = PlaceFixture.lore(bookmarks: moved)
        #expect(lore["world.beland"] == nil)
        // Its title isn't on its bookmark's page, so Aland ends before that page at the latest.
        #expect(!Self.text(lore["world.aland"]).contains("again"))
    }

    @Test func aPlaceEndsBeforeThePageOfATitleThatIsMissing() {
        let renamed = PlaceFixture.bookmarks.map { $0.title == "Béland" ? ("Beta Land", 2) : $0 }
        let aland = PlaceFixture.lore(bookmarks: renamed)["world.aland"]
        #expect(Self.text(aland) == "\(PlaceFixture.full("Aland")) goes on")
    }

    @Test func readsNothingFromABookWithoutBookmarks() {
        #expect(PlaceFixture.lore(bookmarks: []).isEmpty)
    }

    @Test func theLastPlaceEndsWithTheBook() {
        let lore = PlaceFixture.lore(bookmarks: Array(PlaceFixture.bookmarks.dropLast()))
        #expect(Self.text(lore["world.celand"]).contains("again"))
        #expect(lore["world.low-lands"]?.sidebars.last?.heading == "Not Read")
    }
}

/// The reader on a real PDF, with bookmarks at two depths.
@Suite struct PlaceDocumentTests {
    /// Lines wide enough to be a page's prose.
    static let region = "The region is a wide and quiet country, known for its sheep and for little else."
    static let aland = "Aland is flat, and those who live there would not have it any other way at all."
    static let beland = "Beland is not, and those who live there walk uphill to their neighbors and back."

    static func outline(_ title: String, to page: PDFPage?) -> PDFOutline {
        let outline = PDFOutline()
        outline.label = title
        if let page { outline.destination = PDFDestination(page: page, at: .zero) }
        return outline
    }

    static func document() throws -> PDFDocument {
        let title = { (text: String, baseline: CGFloat) in
            PDFFixture.text(text, at: 60, baseline, font: "Times-Bold", size: 16)
        }
        let drawn = try #require(PDFFixture(pages: [
            [PDFFixture.text(region, at: 60, 700), title("Aland", 660),
             PDFFixture.text(aland, at: 60, 640)],
            [title("Beland", 700), PDFFixture.text(beland, at: 60, 680)]
        ]).document())
        // In a new document, since one made from data is written to a file without the bookmarks added to it.
        let document = PDFDocument()
        for index in 0..<drawn.pageCount { document.insert(try #require(drawn.page(at: index)), at: index) }
        let root = PDFOutline()
        let lowLands = outline("Low Lands", to: document.page(at: 0))
        root.insertChild(lowLands, at: 0)
        lowLands.insertChild(outline("Aland", to: document.page(at: 0)), at: 0)
        lowLands.insertChild(outline("Béland", to: document.page(at: 1)), at: 1)
        lowLands.insertChild(outline("Nowhere", to: nil), at: 2)
        document.outlineRoot = root
        return document
    }

    @Test func readsADocumentByItsBookmarks() throws {
        let document = try Self.document()
        let bookmarks = PlaceBookmark.all(in: document)
        #expect(bookmarks.map(\.key) == ["lowlands", "aland", "beland"])
        #expect(bookmarks.map(\.page) == [0, 0, 1])
        let lore = PlaceReader(places: PlaceFixture.places, style: PlaceFixture.style).lore(in: document)
        #expect(lore.mapValues { PlaceReaderTests.text($0) } == [
            "world.low-lands": Self.region, "world.aland": Self.aland, "world.beland": Self.beland
        ])
        #expect(PlaceBookmark.all(in: PDFDocument()).isEmpty)
    }
}

@Suite struct PlaceSidebarTests {
    static func sidebars() throws -> [PlaceSidebar] {
        try #require(PlaceFixture.lore()["world.low-lands"]).sidebars
    }

    @Test func givesTheRegionTheSidebarsOfItsPlacesPages() throws {
        // Without the lamp, an item, the lamplighters' feat, and what follows the last place.
        #expect(try Self.sidebars().map(\.heading) == ["Timeline", "Notable Figures", "Bears"])
        #expect(try Self.sidebars().map(\.page) == ["2", "3", "4"])
    }

    @Test func aTimelineGoesOnOverThePage() throws {
        #expect(try Self.sidebars()[0].sections == [DetailsSection(paragraphs: [
            .init("A town is built.", label: "1 AR"),
            .init("A tower falls and is rebuilt.", label: "Circa 4,606 AR")
        ])])
    }

    @Test func eachFigureIsASectionAndACaptionIsNot() throws {
        #expect(try Self.sidebars()[1].sections == [
            DetailsSection(paragraphs: [.init("These are known.")]),
            DetailsSection(heading: "King Otto II", paragraphs: [.init("Otto rules.")]),
            DetailsSection(heading: "Queen Ann", paragraphs: [.init("Ann rules too.")])
        ])
    }

    @Test func splitsParagraphsAfterAShortLineAndKeepsWordsInAnotherFont() throws {
        #expect(try Self.sidebars()[2].sections.first?.paragraphs == [
            .init("Bears live here and roam. Few."), .init("Bears sleep in the winter. honey cake Good Bears")
        ])
    }

    @Test func readsAYearOnlyAtALinesStart() {
        #expect(SidebarParagraphs.year(in: "–4363 ar Before") ?? ("", "") == ("–4363 AR", "Before"))
        #expect(SidebarParagraphs.year(in: "4719 arrivals") == nil)
        #expect(SidebarParagraphs.year(in: "in 4719 ar") == nil)
    }

    @Test func anIndentAfterASentenceStartsAParagraph() {
        let lines = [("One ends here for good.", 60), ("Two starts indented and", 69), ("goes on.", 60)]
            .enumerated().map { index, line in
                TextLine(runs: [TextRun(text: line.0, font: "Times-Roman", size: 9)],
                         bounds: CGRect(x: CGFloat(line.1), y: 700 - CGFloat(index) * 12, width: 120, height: 10))
            }
        #expect(SidebarParagraphs(lines: lines).read().map(\.text)
            == ["One ends here for good.", "Two starts indented and goes on."])
    }
}

@Suite struct PlaceTests {
    @Test func anIDIsTheNamesSlug() {
        #expect(Place(name: "The Lake of Mists and Veils", region: "Broken Lands").id
            == "world.the-lake-of-mists-and-veils")
        #expect(Place(name: "Geb’s Rest – Élan").id == "world.gebs-rest-elan")
        #expect(Place(name: "Geb").isRegion && !Place(name: "Geb", region: "Impossible Lands").isRegion)
    }

    @Test func shipsTheWorldGuidesStyle() throws {
        let style = try #require(PlaceStyle.bundled["Pathfinder Lost Omens World Guide"])
        func kind(_ runs: TextRun...) -> PlaceStyle.Kind? { style.kind(of: TextLine(runs: runs, bounds: .zero)) }
        func kind(_ text: String, _ font: String, _ size: CGFloat) -> PlaceStyle.Kind? {
            kind(TextRun(text: text, font: font, size: size))
        }
        // The size tells, whatever font stands in for the book's.
        #expect(kind("Words", "SabonLTStd-Roman", 9) == .text && kind("Words", "Helvetica", 8.5) == .text)
        #expect(kind("Words", "Taroca", 16) == .title && kind("Words", "Helvetica", 16) == .title)
        #expect(kind("Words", "Helvetica", 14) == nil && kind("12", "Gin-Regular", 10) == nil)
        #expect(kind("A TOWER", "Gin-Regular", 9) == nil)
        #expect(kind("LAMP", "Gin-Regular", 12) == .section && kind("LAMP", "GoodOT-CondBold", 12) == .rules)
        #expect(kind("LAMP ITEM 1", "Helvetica", 12) == .rules)
        // Small capitals: the first letter is as large as a heading, most of the others as small as the text.
        #expect(kind(TextRun(text: "O", font: "Gin-Regular-SC700", size: 12),
                     TextRun(text: "ld lamps", font: "Gin-Regular-SC700", size: 8.4)) == .section)
    }

    @Test func roundTripsThroughJSON() throws {
        let lore = PlaceFixture.lore()
        #expect(lore.count == 4)
        #expect(try JSONDecoder().decode([String: PlaceLore].self, from: JSONEncoder().encode(lore)) == lore)
    }
}

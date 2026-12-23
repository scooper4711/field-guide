import CoreGraphics
@testable import SourcebookLore

/// A made-up book about places, set as Lost Omens: World Guide is: a wide column of prose beside a narrow one of
/// sidebars, which changes sides from page to page. Its pages are lines, not a PDF: drawing one asks `fontd` for each
/// font, which can hang when many tests do it at once.
enum PlaceFixture {
    typealias Bookmark = (title: String, page: Int)

    static let display = "Courier-Bold"
    static let sidebarFont = "Times-Roman"

    static let rulesFont = "Courier"

    static let style = PlaceStyle(title: 16, section: 12, sidebar: 11, part: 10, text: [9, 8.5], rulesFont: rulesFont)

    static let places = [
        Place(name: "Low Lands"), Place(name: "Aland", region: "Low Lands"), Place(name: "Béland", region: "Low Lands"),
        Place(name: "Celand", region: "Low Lands")
    ]
    static let bookmarks: [Bookmark] = [
        ("Low Lands", 0), ("Aland", 1), ("Béland", 2), ("Celand", 2), ("Backgrounds", 4)
    ]

    /// Where the prose column starts: on the right of a left-hand page, on the left of a right-hand one.
    static let (leftHand, rightHand): (CGFloat, CGFloat) = (234, 54)
    /// Where the sidebar column starts on a left-hand and a right-hand page.
    static let (leftMargin, rightMargin): (CGFloat, CGFloat) = (67, 415)

    /// A line of body text that fills the prose column.
    static func full(_ word: String) -> String {
        ([word] + Array(repeating: "filler", count: 10)).joined(separator: " ")
    }

    /// A line, about as wide and tall as its font would set it.
    static func line(_ run: TextRun, _ left: CGFloat, _ baseline: CGFloat) -> TextLine {
        TextLine(runs: [run], bounds: CGRect(x: left, y: baseline - run.size * 0.2,
                                             width: CGFloat(run.text.count) * run.size / 2, height: run.size * 1.15))
    }

    static func body(_ text: String, _ left: CGFloat, _ baseline: CGFloat) -> TextLine {
        line(TextRun(text: text, font: "Helvetica", size: 9), left, baseline)
    }

    static func heading(_ text: String, _ left: CGFloat, _ baseline: CGFloat, size: CGFloat) -> TextLine {
        line(TextRun(text: text, font: display, size: size), left, baseline)
    }

    static func side(_ text: String, _ left: CGFloat, _ baseline: CGFloat, size: CGFloat = 9) -> TextLine {
        line(TextRun(text: text, font: sidebarFont, size: size), left, baseline)
    }

    /// The heading of an item's or feat's stat block.
    static func rules(_ text: String, _ left: CGFloat, _ baseline: CGFloat) -> TextLine {
        line(TextRun(text: text, font: rulesFont, size: 12), left, baseline)
    }

    /// The region's map: its name set as a title, and labels, with no body text.
    static let map = [heading("Low Lands", 54, 366, size: 16), side("Capital: Atown", 54, 300)]

    /// The region's introduction, then Aland, beside a timeline.
    static let introduction = [
        body(full("Region"), leftHand, 700), body("ends.", leftHand, 688),
        heading("Aland", leftHand, 660, size: 16),
        body(full("Aland"), leftHand, 640), body("goes on", leftHand, 628),
        heading("TIMELINE", leftMargin, 700, size: 11),
        side("1 ar", leftMargin, 686), side("A town is built.", 103, 686),
        side("Circa", leftMargin, 674), side("4,606 ar A tower", leftMargin, 662), side("falls and", 103, 650)
    ]

    /// Aland's end and an item, then Béland and Celand, beside the timeline's end and Notable Figures.
    static let sharedPage = [
        body(full("North") + ".", rightHand, 700),
        heading("The Old", rightHand, 676, size: 12), heading("Harbor", rightHand, 662, size: 12),
        body(full("Ships"), rightHand, 646), body("sail.", rightHand, 634),
        rules("HARBOR ROPE ITEM 1", rightHand, 612),
        body("Price 1 gp", rightHand, 598),
        heading("Beland", rightHand, 560, size: 16), body(full("Béland") + ".", rightHand, 540),
        heading("Celand", rightHand, 500, size: 16), body(full("Celand") + ".", rightHand, 480),
        side("is rebuilt.", rightMargin, 700),
        heading("NOTABLE", rightMargin, 676, size: 11), heading("FIGURES", rightMargin, 664, size: 11),
        side("These are known.", rightMargin, 650),
        heading("KING OTTO II", rightMargin, 630, size: 10), side("Otto rules.", rightMargin, 616, size: 8.5),
        heading("QUEEN ANN", rightMargin, 590, size: 10), side("Ann rules too.", rightMargin, 576),
        heading("ANN’S TOWER", rightMargin, 80, size: 10), heading("2", rightMargin, 40, size: 10),
        // The chapter's tab, at the page's edge.
        side("Low Lands", 560, 640)
    ]

    /// Celand's end, beside a sidebar with a small heading and one that presents an item.
    static let lastPage = [
        body(full("Celand again") + ".", leftHand, 700),
        heading("BEARS", leftMargin, 700, size: 10), side("Bears live here and roam.", leftMargin, 686),
        side("Few.", leftMargin, 674), side("Bears sleep in the winter.", leftMargin, 662),
        side("honey cake", leftMargin, 650), body("Good Bears", leftMargin, 638),
        heading("A LAMP", leftMargin, 600, size: 11), side("This item is useful.", leftMargin, 586),
        rules("LAMP ITEM 0", leftMargin, 560), side("Price 2 gp", leftMargin, 546),
        // A feat whose level stands apart from its name, which alone reads as a heading.
        heading("LAMPLIGHTERS", leftMargin, 500, size: 11), side("They light lamps.", leftMargin, 486),
        rules("LIGHT A LAMP", leftMargin, 460), rules("FEAT 2", 170, 460), side("You light it.", leftMargin, 446)
    ]

    /// The rules after the region's places.
    static let backgrounds = [
        heading("Backgrounds", 67, 700, size: 16), body(full("Rules"), 67, 680),
        heading("NOT READ", 450, 700, size: 11), side("Rules only.", 450, 686)
    ]

    static func lore(bookmarks: [Bookmark] = bookmarks) -> [String: PlaceLore] {
        let pages = [map, introduction, sharedPage, lastPage, backgrounds].enumerated().map { index, lines in
            PlacePage(lines: lines, width: 600, label: String(index + 1), style: style)
        }
        let marks = bookmarks.map { PlaceBookmark(key: TextRepair.matchKey($0.title), page: $0.page) }
        return PlaceReader(places: places, style: style)
            .lore(in: PlaceBook(pages: pages, bookmarks: marks, style: style))
    }
}

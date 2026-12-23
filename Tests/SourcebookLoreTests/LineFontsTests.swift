import CoreGraphics
import PDFKit
import SourcebookLoreTestSupport
import Testing
@testable import SourcebookLore

@Suite("Fonts the device doesn't have")
struct LineFontsTests {
    typealias Fixture = PDFFixture

    @Test("A bold label is told from the text after it, on every line")
    func labels() throws {
        let document = try #require(UninstalledFontPDF(pages: [[
            Fixture.stat("Edicts", "be kind to others", at: 80, 700), Fixture.stat("Anathema", "lie", at: 80, 688),
            Fixture.text("Plain words.", at: 80, 676)
        ]]).document())
        let lines = PageText.lines(of: try #require(document.page(at: 0)))
        #expect(lines.map { $0.runs.map(\.font) } == [
            ["Madeup-Bold", "Madeup-Regular"], ["Madeup-Bold", "Madeup-Regular"], ["Madeup-Regular"]
        ])
        #expect(lines.first?.runs.first?.text.hasPrefix("Edicts") == true && lines.last?.text == "Plain words.")
        #expect(lines.map(\.size) == [9, 9, 9])
    }

    @Test("A bold label is told from the text after it on a page that is stored turned",
          arguments: UninstalledFontPDF.Turn.allCases)
    func turned(_ turn: UninstalledFontPDF.Turn) throws {
        let document = try #require(UninstalledFontPDF(pages: [[
            Fixture.stat("Edicts", "be kind to others", at: 80, 500)
        ]], turn: turn).document())
        let page = try #require(document.page(at: 0))
        let line = try #require(page.selection(for: page.bounds(for: .mediaBox))?.selectionsByLine().first)
        let fonts = LineFonts(page)
        let runs = fonts.runs(of: try #require(line.attributedString), from: line)
        #expect(runs.map(\.font) == ["Madeup-Bold", "Madeup-Regular"] && fonts.unmatched == 0)
    }

    @Test("Text that can't be matched with the page keeps PDFKit's font, and is counted")
    func unmatched() throws {
        let document = try #require(UninstalledFontPDF(pages: [[
            Fixture.stat("Edicts", "be kind to others", at: 80, 700), Fixture.text("Plain words.", at: 80, 676)
        ]]).document())
        let page = try #require(document.page(at: 0))
        let line = try #require(page.selection(for: page.bounds(for: .mediaBox))?.selectionsByLine().first)
        let fonts = LineFonts(page)
        #expect(fonts.runs(of: try #require(line.attributedString), from: line).count == 2 && fonts.unmatched == 0)
        let runs = fonts.runs(of: NSAttributedString(string: "Something else"), from: line)
        #expect(runs.map(\.text) == ["Something else"] && fonts.unmatched == 1)
    }

    @Test("A deity's write-up reads the same with and without its fonts")
    func deities() throws {
        let names = ["Abadar", "Chavazvug", "Yamasoth"]
        let (installed, missing) = (try #require(PDFFixture(pages: DeityWriteupsTests.pages).document()),
                                    try #require(UninstalledFontPDF(pages: DeityWriteupsTests.pages).document()))
        let expected = DeityWriteups(names: names).writeups(in: installed)
        #expect(expected["Abadar"]?.statLines.count == 5)
        #expect(DeityWriteups(names: names).writeups(in: missing) == expected)
    }

    /// The made-up fonts' letters are wide and have no dagger, so the edicts are shorter and the names plain.
    private static let table = DeityTableTests.page.map { piece in
        let shorter = ["Bring civilization to the frontiers,": "Bring law to frontiers,",
                       "earn wealth through hard work and": "earn wealth through", "© 2024, Paizo Inc.": "2024"]
        return PDFFixture.Piece(runs: piece.runs.map { run in
            let text = shorter[run.text] ?? run.text.replacingOccurrences(of: "†", with: "")
            return TextRun(text: text, font: run.font, size: run.size)
        }, origin: piece.origin)
    }

    @Test("A table's rows read the same with and without its fonts")
    func tables() throws {
        let table = DeityTable(names: ["Abadar", "Arazni"])
        let expected = table.rows(in: try #require(PDFFixture(pages: [Self.table]).document()))
        #expect(expected["Abadar"]?.map(\.text) == [
            "Master of the First Vault", "Bring law to frontiers, earn wealth through trade, follow the rule of law",
            "Golden key"
        ])
        #expect(table.rows(in: try #require(UninstalledFontPDF(pages: [Self.table]).document())) == expected)
    }

    @Test("A stat line goes on in its font's italic, not in another family")
    func continuation() {
        func line(_ runs: [TextRun], left: CGFloat) -> TextLine {
            TextLine(runs: runs, bounds: CGRect(x: left, y: 0, width: 200, height: 10))
        }
        let stat = line([TextRun(text: "Cleric Spells", font: "GoodOT-Bold", size: 9),
                         TextRun(text: " 1st: ", font: "GoodOT", size: 9)], left: 80)
        let spell = line([TextRun(text: "wall of force", font: "GoodOT-Italic", size: 9)], left: 89)
        let prose = line([TextRun(text: "She walks", font: "SabonLTStd-Roman", size: 9)], left: 89)
        #expect(WriteupReader.continues(spell, statLine: stat) && !WriteupReader.continues(prose, statLine: stat))
    }

    @Test("A bold heading ends a creature's prose only in the stat blocks' font family", arguments: [
        ("RomicStd-Bold", 14.0, 17.0, "Before it. After it."), ("GoodOT-Bold", 14, 17, "Before it."),
        ("RomicStd-Bold", 9, 10, "Before it.")
    ])
    func headings(font: String, size: Double, height: Double, prose: String) {
        func line(_ text: String, font: String = "SabonLTStd-Roman", size: Double = 9,
                  height: Double = 10) -> TextLine {
            TextLine(runs: [TextRun(text: text, font: font, size: size)],
                     bounds: CGRect(x: 80, y: 0, width: 200, height: height))
        }
        let lines = [
            line("Renali", font: "RomicStd-Bold", size: 20, height: 24), line("Before it."),
            line("Campaign Role", font: font, size: size, height: height), line("After it."),
            line("RENALI CREATURE 4", font: "GoodOT-CondBold", size: 12, height: 13)
        ]
        let lore = CreatureSection(lines: lines, bodySize: 9).lore(from: 0, to: 4, creatureHeight: 24)
        #expect(lore.paragraphs.joined(separator: " ") == prose)
    }
}

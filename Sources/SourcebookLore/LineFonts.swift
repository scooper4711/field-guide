import CoreGraphics
import Foundation
import OSLog
import PageFonts
import PDFKit

/// Gives a page's runs of text the names of the fonts the PDF sets them in.
///
/// PDFKit names a font only when it is installed. On an iPad it says Helvetica for every font of a rulebook, bold or
/// not, and gives a bold label and the text after it as one run (#230). The page's drawing commands hold the names.
final class LineFonts {
    private static let log = Logger(subsystem: "io.github.scooper4711.FieldGuide", category: "LineFonts")

    private let page: PDFPage
    private let pageText: NSString
    private let reader: PageFontReader?
    /// How many pieces of text have fonts PDFKit named, which can be wrong, since the page's commands didn't tell.
    private(set) var unmatched = 0

    init(_ page: PDFPage) {
        self.page = page
        pageText = (page.string ?? "") as NSString
        reader = page.pageRef.map(PageFontReader.init)
    }

    /// The runs of `text`, which PDFKit read from `piece`, cut where the font changes. Text no drawing command
    /// covers keeps the font PDFKit names.
    func runs(of text: NSAttributedString, from piece: PDFSelection) -> [TextRun] {
        let runs = PageText.runs(of: text)
        guard let reader else { return unmatched(runs) }
        let names = Set(spans(in: piece.bounds(for: page), of: reader).map(\.fontName))
        if names.count == 1, let name = names.first {
            return runs.map { TextRun(text: $0.text, font: name, size: $0.size) }
        }
        guard names.count > 1, let places = places(of: text.string as NSString, in: piece) else {
            return unmatched(runs)
        }
        var start = 0
        return runs.flatMap { run in
            let length = run.text.utf16.count
            defer { start += length }
            return cut(run, at: Array(places[start..<(start + length)]), by: reader)
        }
    }

    /// Logs, once for the page, the pieces whose fonts PDFKit named.
    func logUnmatched() {
        guard unmatched > 0 else { return }
        Self.log.error("""
            Kept PDFKit's fonts for \(self.unmatched) pieces of text on page \(self.page.label ?? "?", privacy: .public)
            """)
    }

    private func unmatched(_ runs: [TextRun]) -> [TextRun] {
        if runs.contains(where: { !$0.text.allSatisfy(\.isWhitespace) }) { unmatched += 1 }
        return runs
    }

    /// Where each character of `text` is in the page's text; nil when the two don't agree. The range PDFKit gives a
    /// line takes in the line break after it, which its text leaves out.
    private func places(of text: NSString, in piece: PDFSelection) -> [Int]? {
        let places = (0..<piece.numberOfTextRanges(on: page)).flatMap { index in
            Array(Range(piece.range(at: index, on: page)) ?? 0..<0)
        }.prefix(text.length)
        guard places.count == text.length, zip(0..<text.length, places).allSatisfy({ index, place in
            place < pageText.length && text.character(at: index) == pageText.character(at: place)
        }) else { return nil }
        return Array(places)
    }

    /// The horizontal text drawn in `bounds`, a line's bounds as PDFKit gives them. The reader's text is upright, also
    /// on a page that is stored turned, so they are turned the same way first.
    private func spans(in bounds: CGRect, of reader: PageFontReader) -> [FontSpan] {
        let area = bounds.applying(reader.upright)
        return reader.graphics.fontSpans.filter { span in
            span.isHorizontal && span.start.y >= area.minY - 1 && span.start.y <= area.maxY
                && span.end.x >= area.minX && span.start.x <= area.maxX
        }
    }

    /// `run` cut where the font of its characters changes; `places` are their places in the page's text. A space goes
    /// with the character before it, and so does a character no command is found for.
    private func cut(_ run: TextRun, at places: [Int], by reader: PageFontReader) -> [TextRun] {
        var pieces: [TextRun] = []
        var place = 0
        for character in run.text {
            let range = NSRange(location: places[place], length: character.utf16.count)
            place += character.utf16.count
            let known = character.isWhitespace ? nil : font(at: range, by: reader)
            let name = known ?? pieces.last?.font ?? run.font
            if known == nil, pieces.isEmpty, !character.isWhitespace { unmatched += 1 }
            if pieces.last?.font == name {
                pieces[pieces.count - 1].text.append(character)
            } else {
                pieces.append(TextRun(text: String(character), font: name, size: run.size))
            }
        }
        return pieces
    }

    private func font(at range: NSRange, by reader: PageFontReader) -> String? {
        page.selection(for: range).flatMap { reader.font(at: $0.bounds(for: page)) }?.fontName
    }
}

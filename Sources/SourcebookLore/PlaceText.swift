import CoreGraphics
import Foundation

/// Collects lines under their headings, and makes sections of them. Lines are kept apart by page: where a column's
/// edges are, which tells where paragraphs end, changes from page to page.
struct PlaceText {
    private struct Part {
        var heading = ""
        /// The heading's last line, which a heading on two lines goes on from.
        var headingLine: TextLine?
        var pages: [(page: Int, lines: [TextLine])] = []
    }

    private var parts = [Part()]

    var isEmpty: Bool { parts.allSatisfy(\.pages.isEmpty) }

    /// Starts a section; a heading right under another continues it.
    mutating func open(_ heading: String, at line: TextLine) {
        if let last = parts.last, last.pages.isEmpty, let above = last.headingLine,
           line.continuesHeading(above) {
            parts[parts.count - 1].heading += " " + heading
            parts[parts.count - 1].headingLine = line
        } else {
            parts.append(Part(heading: heading, headingLine: line))
        }
    }

    mutating func add(_ line: TextLine, on page: Int) {
        let last = parts.count - 1
        if parts[last].pages.last?.page != page { parts[last].pages.append((page, [])) }
        parts[last].pages[parts[last].pages.count - 1].lines.append(line)
    }

    /// The sections that have text, `paragraphs` making a page's lines into paragraphs. A paragraph that a page's end
    /// cuts mid-sentence is joined again.
    func sections(_ paragraphs: ([TextLine]) -> [DetailsSection.Paragraph]) -> [DetailsSection] {
        parts.compactMap { part in
            let joined = part.pages.map { paragraphs($0.lines) }.reduce([], Self.join)
            return joined.isEmpty ? nil : DetailsSection(heading: part.heading, paragraphs: joined)
        }
    }

    /// The characters a sentence ends in, with a closing quote or parenthesis after it.
    static let sentenceEnds = ".!?:”’\")"

    private static func join(_ paragraphs: [DetailsSection.Paragraph],
                             _ next: [DetailsSection.Paragraph]) -> [DetailsSection.Paragraph] {
        guard var last = paragraphs.last, let first = next.first, first.label.isEmpty,
              let end = last.text.last, !sentenceEnds.contains(end) else { return paragraphs + next }
        last.text = TextRepair.join([last.text, first.text])
        return paragraphs.dropLast() + [last] + next.dropFirst()
    }
}

extension TextLine {
    /// True when the line is right under `heading`, as the second line of a heading is.
    func continuesHeading(_ heading: TextLine) -> Bool {
        (0...heading.bounds.height * 1.2).contains(heading.bounds.minY - bounds.minY)
    }
}

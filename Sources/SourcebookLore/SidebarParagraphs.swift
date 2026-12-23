import CoreGraphics
import Foundation

/// Splits a sidebar's lines into paragraphs. Its text is ragged, set against either edge and wrapped around pictures,
/// so a line's end says less than in the prose column: a paragraph starts after a sentence that ends well short of
/// the text's width, or with an indent. A year ("4606 AR", "Circa –4363 AR") labels the paragraph it opens, up to
/// the next year.
struct SidebarParagraphs {
    private struct Chunk {
        var label = ""
        var lines: [String] = []
    }

    let lines: [TextLine]

    func read() -> [DetailsSection.Paragraph] {
        var chunks: [Chunk] = []
        for (index, line) in lines.enumerated() {
            if let (year, rest) = Self.year(in: line.text) {
                let isDated = chunks.last?.label == Self.circa
                if isDated { chunks.removeLast() }
                chunks.append(Chunk(label: isDated ? "\(Self.circa) \(year)" : year, lines: [rest]))
            } else if line.text == Self.circa {
                chunks.append(Chunk(label: Self.circa))
            } else if let last = chunks.last, !last.label.isEmpty || !startsParagraph(at: index) {
                chunks[chunks.count - 1].lines.append(line.text)
            } else {
                chunks.append(Chunk(lines: [line.text]))
            }
        }
        return chunks.map { DetailsSection.Paragraph(TextRepair.join($0.lines), label: $0.label) }
            .filter { !$0.text.isEmpty }
    }

    /// Set on a line of its own over a year.
    private static let circa = "Circa"

    /// The year of Absalom Reckoning a line opens with, its "ar" in small capitals, and the rest of the line.
    static func year(in text: String) -> (year: String, rest: String)? {
        guard let match = text.firstMatch(of: #/^([–-]?\d[\d,]*)\s*(?i:ar)\b/#) else { return nil }
        return ("\(match.1) AR", String(text[match.range.upperBound...]).trimmingCharacters(in: .whitespaces))
    }

    private func startsParagraph(at index: Int) -> Bool {
        guard index > 0, let end = lines[index - 1].text.last,
              PlaceText.sentenceEnds.contains(end) else { return false }
        let (above, line) = (lines[index - 1].bounds, lines[index].bounds)
        let left = lines.map(\.bounds.minX).min() ?? 0
        let width = (lines.map(\.bounds.maxX).max() ?? 0) - left
        let isIndented = above.minX < left + 1 && (6...14).contains(line.minX - above.minX)
        return isIndented || above.width < width * 0.6
    }
}

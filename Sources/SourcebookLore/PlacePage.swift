import CoreGraphics
import Foundation
import PDFKit

/// A page of a book about places, its lines apart by column: the wide one holds the prose, the narrow one beside it,
/// which changes sides from page to page, the sidebars.
struct PlacePage {
    /// The page's number as the book prints it.
    let label: String
    /// The prose column's titles, headings and text, top to bottom.
    let prose: [TextLine]
    /// The other column's lines, top to bottom, without the chapter tabs and page number at the page's edges.
    let margin: [TextLine]

    /// How much of the page's width prose takes, at least. A page without lines as wide has neither column: it is a
    /// region's map or its panel.
    private static let proseShare: CGFloat = 0.4
    /// How much of the page's width its edges take, on either side.
    private static let edgeShare: CGFloat = 0.1

    init(_ page: PDFPage, index: Int, style: PlaceStyle) {
        self.init(lines: PageText.lines(of: page), width: page.bounds(for: .mediaBox).width,
                  label: page.label ?? String(index + 1), style: style)
    }

    init(lines: [TextLine], width: CGFloat, label: String, style: PlaceStyle) {
        self.label = label
        let text = lines.filter { style.kind(of: $0) == .text }.map(\.bounds)
        guard let column = Self.proseColumn(of: text, pageWidth: width) else {
            (prose, margin) = ([], [])
            return
        }
        let content = (width * Self.edgeShare)...(width * (1 - Self.edgeShare))
        prose = ColumnOrder.rows(of: lines.filter { column.contains($0.bounds.midX) && style.kind(of: $0) != nil })
        margin = ColumnOrder.rows(of: lines.filter { line in
            !column.contains(line.bounds.midX) && content.contains(line.bounds.midX)
        })
    }

    /// Where the prose column is: around the widest line of text, as wide as the lines above and below it.
    private static func proseColumn(of text: [CGRect], pageWidth: CGFloat) -> ClosedRange<CGFloat>? {
        guard let widest = text.max(by: { $0.width < $1.width }), widest.width > pageWidth * proseShare
        else { return nil }
        let column = text.filter { $0.minX < widest.maxX && $0.maxX > widest.minX }
        return (column.map(\.minX).min() ?? widest.minX)...(column.map(\.maxX).max() ?? widest.maxX)
    }
}

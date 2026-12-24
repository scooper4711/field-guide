import CoreGraphics

/// The sample's places, in the sizes `place-styles.json` gives for it: a page for each region, with a sidebar beside
/// its introduction, then one for each of its places.
extension SampleSourcebook {
    /// A region of the world and its places.
    public struct Region: Sendable {
        public var name: String
        public var places: [String]

        public init(_ name: String, places: [String]) {
            self.name = name
            self.places = places
        }
    }

    /// Where the sidebars' column starts, right of the text.
    private static let sidebarColumn: CGFloat = 410
    private static let sidebarCharacters = 24

    func pages(of region: Region) -> [Page] {
        var writer = PageWriter(top: 700)
        writer.heading(region.name.uppercased(), size: 26)
        writer.paragraphs(2, seed: seed + region.name, opening: Self.marker)
        let opening = Page(pieces: writer.pieces + sidebar(beside: region))
        return [opening] + region.places.map { Page(pieces: page(ofPlace: $0)) }
    }

    private func page(ofPlace name: String) -> [PDFFixture.Piece] {
        var writer = PageWriter(top: 700)
        writer.heading(name, size: 16)
        writer.paragraphs(2, seed: seed + name, opening: Self.marker)
        for section in ["Placeholder History", "Placeholder People"] {
            writer.gap()
            writer.heading(section, size: 12)
            writer.paragraphs(1, seed: seed + name + section)
        }
        return writer.pieces
    }

    private func sidebar(beside region: Region) -> [PDFFixture.Piece] {
        var top: CGFloat = 650
        func piece(_ text: String, font: String, size: CGFloat) -> PDFFixture.Piece {
            top -= size + 3
            return PDFFixture.text(text, at: Self.sidebarColumn, top, font: font, size: size)
        }
        var pieces = [piece("Notable Figures", font: PDFFixture.bold, size: 11)]
        for figure in ["Lorem the First", "Ipsum the Second"] {
            pieces.append(piece(figure, font: PDFFixture.bold, size: 10))
            let text = Lorem.paragraph(seed: (seed + region.name + figure).count)
            pieces += Lorem.lines(of: text, width: Self.sidebarCharacters).map {
                piece($0, font: PDFFixture.regular, size: 9)
            }
        }
        return pieces
    }

    /// A bookmark for each region and place. The last one, to the notices, ends the last place's text.
    func bookmarks(pageCount: Int) -> [PDFFixture.Bookmark] {
        guard !regions.isEmpty else { return [] }
        let names = regions.flatMap { [$0.name] + $0.places }
        let last = pageCount - 1
        return names.enumerated().map { PDFFixture.Bookmark($0.element, page: last - names.count + $0.offset) }
            + [PDFFixture.Bookmark("Notices", page: last)]
    }
}

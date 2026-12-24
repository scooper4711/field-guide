import CoreGraphics
import CoreText
import Foundation
import PDFKit
import SourcebookLore

/// Builds small PDFs for tests: pieces of text in given fonts at given points, a page at a time.
public struct PDFFixture: Sendable {
    /// A piece of text: runs in their fonts, starting at `origin`, the baseline's left end.
    public struct Piece: Sendable {
        public var runs: [TextRun]
        public var origin: CGPoint

        public init(runs: [TextRun], origin: CGPoint) {
            self.runs = runs
            self.origin = origin
        }
    }

    public static let regular = "Helvetica"
    public static let bold = "Helvetica-Bold"

    /// A picture drawn into `rect`, as a book's art is.
    public struct Picture: @unchecked Sendable {
        public var image: CGImage
        public var rect: CGRect

        public init(image: CGImage, rect: CGRect) {
            self.image = image
            self.rect = rect
        }
    }

    /// A bookmark: its title, and the index of the page it points to.
    public struct Bookmark: Sendable {
        public var title: String
        public var page: Int

        public init(_ title: String, page: Int) {
            self.title = title
            self.page = page
        }
    }

    public var pageSize = CGSize(width: 600, height: 780)
    public var pages: [[Piece]] = []
    /// The pictures on each page, by the page's index; drawn before its text.
    public var pictures: [Int: [Picture]] = [:]
    /// Paizo's Pathfinder-Icons font file: runs in `ActionIcon.fontName` are drawn with it, and it goes into the
    /// PDF whole and unaltered (`ActionIconEmbedder`).
    public var actionIcons: Data?
    /// Whether the pictures and text are tagged as figures and paragraphs, as Paizo's books are. PDFKit then reads
    /// each picture as an object replacement character.
    public var isTagged = false

    public var bookmarks: [Bookmark] = []

    public init(pages: [[Piece]], pictures: [Int: [Picture]] = [:]) {
        self.pages = pages
        self.pictures = pictures
    }

    /// A piece in one font, its baseline starting at (`left`, `baseline`).
    public static func text(_ text: String, at left: CGFloat, _ baseline: CGFloat, font: String = regular,
                            size: CGFloat = 9) -> Piece {
        Piece(runs: [TextRun(text: text, font: font, size: size)], origin: CGPoint(x: left, y: baseline))
    }

    /// A stat line: a bold label, then its value.
    public static func stat(_ label: String, _ value: String, at left: CGFloat, _ baseline: CGFloat) -> Piece {
        Piece(runs: [TextRun(text: label, font: bold, size: 9), TextRun(text: " " + value, font: regular, size: 9)],
              origin: CGPoint(x: left, y: baseline))
    }

    public func document() -> PDFDocument? {
        data().flatMap(PDFDocument.init(data:))
    }

    /// The PDF file; nil when it couldn't be drawn, or the action icons' font couldn't be put into it.
    public func data() -> Data? {
        let icons = actionIcons.flatMap { CGDataProvider(data: $0 as CFData) }.flatMap(CGFont.init)
        if actionIcons != nil, icons == nil { return nil }
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return nil }
        if !bookmarks.isEmpty { CGPDFContextSetOutline(context, outline) }
        for (index, page) in pages.enumerated() {
            context.beginPDFPage(nil)
            for picture in pictures[index, default: []] {
                tagging(.figure, in: context) { context.draw(picture.image, in: picture.rect) }
            }
            for piece in page {
                tagging(.paragraph, in: context) { draw(piece, in: context, icons: icons) }
            }
            context.endPDFPage()
        }
        context.closePDF()
        guard let actionIcons else { return data as Data }
        return ActionIconEmbedder(font: actionIcons).embedding(in: data as Data)
    }

    private var outline: CFDictionary {
        let children = bookmarks.map { bookmark in
            [kCGPDFOutlineTitle: bookmark.title, kCGPDFOutlineDestination: bookmark.page + 1] as [CFString: Any]
        }
        return [kCGPDFOutlineChildren: children] as CFDictionary
    }

    private func tagging(_ type: CGPDFTagType, in context: CGContext, _ drawing: () -> Void) {
        if isTagged { CGPDFContextBeginTag(context, type, [:] as CFDictionary) }
        drawing()
        if isTagged { CGPDFContextEndTag(context) }
    }

    /// The font for characters the run's own font lacks, such as the plain action symbols ◆ and ⤾.
    static let symbols = "AppleSymbols"

    /// Draws the piece's glyphs one run after another, putting characters the run's font lacks in `symbols`.
    /// CoreText's line layout would pick that fallback itself, by asking `fontd`: a call without a timeout that
    /// hangs the tests when the Mac is busy.
    private func draw(_ piece: Piece, in context: CGContext, icons: CGFont?) {
        var origin = piece.origin
        for run in piece.runs {
            let font = if let icons, run.font == ActionIcon.fontName {
                CTFontCreateWithGraphicsFont(icons, run.size, nil, nil)
            } else {
                CTFontCreateWithName(run.font as CFString, run.size, nil)
            }
            let symbols = CTFontCreateWithName(Self.symbols as CFString, run.size, nil)
            for (characters, isCovered) in segments(of: run.text, in: font) {
                origin.x += draw(characters, in: isCovered ? font : symbols, at: origin, context: context)
            }
        }
    }

    /// The text cut where it moves between characters `font` has and characters it lacks.
    private func segments(of text: String, in font: CTFont) -> [(characters: [UniChar], isCovered: Bool)] {
        var segments: [(characters: [UniChar], isCovered: Bool)] = []
        for scalar in text.unicodeScalars {
            let characters = Array(String(scalar).utf16)
            var glyphs = [CGGlyph](repeating: 0, count: characters.count)
            let isCovered = CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count)
            if let last = segments.last, last.isCovered == isCovered {
                segments[segments.count - 1].characters += characters
            } else {
                segments.append((characters, isCovered))
            }
        }
        return segments
    }

    /// Draws the characters' glyphs from `origin` and returns their width.
    private func draw(_ characters: [UniChar], in font: CTFont, at origin: CGPoint, context: CGContext) -> CGFloat {
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count)
        var advances = [CGSize](repeating: .zero, count: glyphs.count)
        let width = CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &advances, glyphs.count)
        var left = origin.x
        let positions = advances.map { advance in
            defer { left += advance.width }
            return CGPoint(x: left, y: origin.y)
        }
        CTFontDrawGlyphs(font, glyphs, positions, glyphs.count, context)
        return CGFloat(width)
    }
}

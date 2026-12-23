import CoreGraphics
import CoreText
import Foundation
import os
import PDFKit
import PDFKitSafety

/// A stretch of a line set in one font.
public struct TextRun: Equatable, Sendable {
    public var text: String
    /// The font's name in the PDF, such as "GoodOT-Bold".
    public var font: String
    public var size: CGFloat

    public init(text: String, font: String, size: CGFloat) {
        self.text = text
        self.font = font
        self.size = size
    }

    public var isBold: Bool { font.localizedCaseInsensitiveContains("bold") }

    /// The font's name without its style: "SabonLTStd" for both "SabonLTStd-Roman" and "SabonLTStd-Italic".
    public var family: String { font.split(separator: "-").first.map(String.init) ?? font }
}

/// One line of a page's text, in reading order, with where it is on the page.
public struct TextLine: Equatable, Sendable {
    public var runs: [TextRun]
    public var bounds: CGRect

    public init(runs: [TextRun], bounds: CGRect) {
        self.runs = runs
        self.bounds = bounds
    }

    public var text: String { runs.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The size most of the line's letters are set in.
    public var size: CGFloat {
        let sizes = Dictionary(grouping: runs, by: \.size).mapValues { $0.reduce(0) { $0 + $1.text.count } }
        return sizes.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key ?? 0
    }

    /// The font of the line's first letters.
    public var font: String { firstRun?.font ?? "" }

    /// The family of the line's first letters' font, which an italic word at its start doesn't change.
    public var family: String { firstRun?.family ?? "" }

    private var firstRun: TextRun? { runs.first { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty } }

    /// True when the line starts with a bold run, as a stat line's label does.
    public var startsBold: Bool { firstRun?.isBold ?? false }
}

/// A word of a page's text and where it is.
public struct TextWord: Equatable, Sendable {
    public var text: String
    public var bounds: CGRect
}

/// Reads a PDF page's text as lines.
public enum PageText {
    /// Reads a selection's text, or throws why it can't be read.
    typealias TextSource = (PDFSelection) throws -> NSAttributedString

    private static let log = Logger(subsystem: "io.github.scooper4711.FieldGuide", category: "PageText")

    /// The page's lines, or those inside `rect`, in the order PDFKit reads them. Pictures, which PDFKit reads as
    /// object replacement characters on lines as tall and wide as the picture, are left out. So is text PDFKit raises
    /// an exception on, as it once did in the kit (tabletop-kit#232): the page keeps its other lines.
    public static func lines(of page: PDFPage, in rect: CGRect? = nil) -> [TextLine] {
        lines(of: page, in: rect, text: PDFKitSafety.attributedString(of:)) { count, error in
            log.error("""
                Left out \(count) pieces of text on page \(page.label ?? "?", privacy: .public): \
                \(error.localizedDescription, privacy: .public)
                """)
        }
    }

    /// The lines as `text` reads them. `report` is called at most once, with how many pieces of the page's text
    /// couldn't be read and why the first couldn't.
    static func lines(of page: PDFPage, in rect: CGRect? = nil, text: TextSource,
                      report: (Int, any Error) -> Void) -> [TextLine] {
        let area = rect ?? page.bounds(for: .mediaBox)
        guard let selection = page.selection(for: area) else { return [] }
        let pageText = (selection.string?.contains(pictureCharacter) == true ? page.string : nil) as NSString?
        let fonts = LineFonts(page)
        defer { fonts.logUnmatched() }
        var failures: [any Error] = []
        defer { if let first = failures.first { report(failures.count, first) } }
        return selection.selectionsByLine().compactMap { line in
            let runs = textSelections(of: line, on: page, pageText: pageText).flatMap { piece in
                do {
                    return fonts.runs(of: try text(piece), from: piece)
                } catch {
                    failures.append(error)
                    return []
                }
            }.compactMap(withoutPictures)
            guard runs.contains(where: { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }) else { return nil }
            return TextLine(runs: runs, bounds: line.bounds(for: page))
        }
    }

    static let pictureCharacter = "\u{FFFC}"

    /// The pieces of `line` between its pictures, so its attributed string is read without them: PDFKit makes a
    /// text attachment of each picture, whose file type lookup in LaunchServices can trap on iPadOS 27.2. A line
    /// without pictures is returned whole; `pageText`, the page's text, is only needed when the page has pictures.
    /// PDFKit can widen a piece next to a picture to take the picture in, so such a piece is left out too.
    static func textSelections(of line: PDFSelection, on page: PDFPage, pageText: NSString?) -> [PDFSelection] {
        guard hasPicture(line) else { return [line] }
        guard let pageText else { return [] }
        return (0..<line.numberOfTextRanges(on: page)).flatMap { index in
            textRanges(in: line.range(at: index, on: page), of: pageText)
        }.compactMap { page.selection(for: $0) }.filter { !hasPicture($0) }
    }

    private static func hasPicture(_ selection: PDFSelection) -> Bool {
        selection.string?.contains(pictureCharacter) == true
    }

    /// The stretches of `range` in `text` that hold no picture characters.
    static func textRanges(in range: NSRange, of text: NSString) -> [NSRange] {
        let picture = (pictureCharacter as NSString).character(at: 0)
        let end = min(NSMaxRange(range), text.length)
        var ranges: [NSRange] = []
        var start = range.location
        for index in range.location..<max(range.location, end) where text.character(at: index) == picture {
            if index > start { ranges.append(NSRange(location: start, length: index - start)) }
            start = index + 1
        }
        if end > start { ranges.append(NSRange(location: start, length: end - start)) }
        return ranges
    }

    /// The run without picture characters or control characters (some fonts' action icons read back as them); nil
    /// when nothing else is left.
    static func withoutPictures(_ run: TextRun) -> TextRun? {
        let scalars = run.text.unicodeScalars.filter { scalar in
            String(scalar) != pictureCharacter && !(CharacterSet.controlCharacters.contains(scalar) && scalar != "\t")
        }
        guard scalars.count != run.text.unicodeScalars.count else { return run }
        let text = String(String.UnicodeScalarView(scalars))
        return text.isEmpty ? nil : TextRun(text: text, font: run.font, size: run.size)
    }

    /// The page's words matching `pattern`, each with its own bounds. Selecting a range of the page's text gives
    /// exact bounds, unlike `PDFPage.characterBounds(at:)`, which can be a character off.
    public static func words(of page: PDFPage, matching pattern: String) -> [TextWord] {
        guard let string = page.string, let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(string.startIndex..., in: string)
        return expression.matches(in: string, range: range).compactMap { match in
            guard let selection = page.selection(for: match.range), let text = selection.string else { return nil }
            return TextWord(text: text, bounds: selection.bounds(for: page))
        }
    }

    static func runs(of text: NSAttributedString) -> [TextRun] {
        var runs: [TextRun] = []
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: text.length)) { font, range, _ in
            let piece = (text.string as NSString).substring(with: range)
            let (name, size) = describe(font)
            runs.append(TextRun(text: piece, font: name, size: size))
        }
        return runs
    }

    /// The name and size of a font attribute: an `NSFont` on the Mac, a `UIFont` on the iPad, both of them `CTFont`s.
    static func describe(_ font: Any?) -> (String, CGFloat) {
        guard let font, CFGetTypeID(font as CFTypeRef) == CTFontGetTypeID() else { return ("", 0) }
        // The type ID was checked above, so the cast cannot fail.
        let ctFont = font as! CTFont // swiftlint:disable:this force_cast
        return (CTFontCopyPostScriptName(ctFont) as String, CTFontGetSize(ctFont))
    }
}

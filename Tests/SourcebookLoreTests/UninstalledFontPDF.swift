import CoreGraphics
import Foundation
import PDFKit
import SourcebookLoreTestSupport

/// A PDF of the fixture's pieces whose fonts exist on no device, written by hand. PDFKit stands in Helvetica for them
/// without bold, as an iPad does for a rulebook's fonts, also on a Mac that has those installed (#230).
struct UninstalledFontPDF {
    var pages: [[PDFFixture.Piece]]
    var turn = Turn.none

    /// How a page is stored turned: the angle a viewer turns it by, and the matrix its text is drawn with so that the
    /// viewer shows it upright.
    enum Turn: String, CaseIterable {
        case none = "", quarter = "/Rotate 90", half = "/Rotate 180", threeQuarters = "/Rotate 270"

        var matrix: String {
            switch self {
            case .none: "1 0 0 1 0 0"
            case .quarter: "0 1 -1 0 600 0"
            case .half: "-1 0 0 -1 600 780"
            case .threeQuarters: "0 -1 1 0 0 780"
            }
        }
    }

    func document() -> PDFDocument? { PDFDocument(data: data) }

    private var data: Data {
        let kids = pages.indices.map { "\(5 + $0 * 2) 0 R" }.joined(separator: " ")
        var objects = [
            "<</Type/Catalog/Pages 2 0 R>>", "<</Type/Pages/Kids[\(kids)]/Count \(pages.count)>>",
            Self.font("Madeup-Bold"), Self.font("Madeup-Regular")
        ]
        for (index, pieces) in pages.enumerated() {
            let content = "\(turn.matrix) cm\n" + pieces.map(Self.commands).joined(separator: "\n")
            objects.append("<</Type/Page/Parent 2 0 R/MediaBox[0 0 600 780]\(turn.rawValue)"
                           + "/Contents \(6 + index * 2) 0 R/Resources<</Font<</B 3 0 R/R 4 0 R>>>>>>")
            objects.append("<</Length \(content.utf8.count)>>stream\n\(content)\nendstream")
        }
        return Self.file(of: objects)
    }

    private static func commands(for piece: PDFFixture.Piece) -> String {
        let shown = piece.runs.map { run in
            // WinAnsi's apostrophe; the rest of the fixtures' text is ASCII.
            let text = run.text.replacingOccurrences(of: "’", with: "\\222")
            return "/\(run.isBold ? "B" : "R") \(run.size) Tf (\(text)) Tj"
        }
        return "BT \(piece.origin.x) \(piece.origin.y) Td \(shown.joined(separator: " ")) ET"
    }

    /// Every character is half as wide as the font size.
    private static func font(_ name: String) -> String {
        let widths = Array(repeating: "500", count: 224).joined(separator: " ")
        return """
        <</Type/Font/Subtype/TrueType/BaseFont/\(name)/Encoding/WinAnsiEncoding/FirstChar 32/LastChar 255
        /Widths[\(widths)]/FontDescriptor<</Type/FontDescriptor/FontName/\(name)/Flags 32/FontBBox[0 -200 1000 800]
        /ItalicAngle 0/Ascent 800/Descent -200/CapHeight 700/StemV 80>>>>
        """
    }

    private static func file(of objects: [String]) -> Data {
        var text = "%PDF-1.4\n"
        var offsets: [Int] = []
        for (index, object) in objects.enumerated() {
            offsets.append(text.utf8.count)
            text += "\(index + 1) 0 obj\n\(object)\nendobj\n"
        }
        let table = text.utf8.count
        text += "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        text += offsets.map { String(format: "%010d 00000 n \n", $0) }.joined()
        text += "trailer<</Size \(objects.count + 1)/Root 1 0 R>>\nstartxref\n\(table)\n%%EOF"
        return Data(text.utf8)
    }
}

import ArtPieces
import Foundation
import PaintedSkins
import Testing
@testable import FieldGuideUI

/// The page's colors against what they are drawn on, from `entry.css` and the kit's painted panels, so a change to
/// either is checked again.
@Suite("Page contrast")
struct PageContrastTests {
    @Test("A painted page's and popover's text, muted text and links read on their panel",
          arguments: [SkinTable.parchment, .starship], [SkinSlot.panel, .popover])
    func paintedInk(table: SkinTable, slot: SkinSlot) throws {
        let face = try #require(table.faces[slot])
        let colors = PageColors(face)
        for ink in [colors.text, colors.muted, colors.link] {
            #expect(Contrast.ratio(ink, face.ground) >= Contrast.readable, "\(table.id) \(slot) ink \(ink.value)")
        }
    }

    @Test("A light painted page's diagram lines and bars stand out from its panel",
          arguments: [SkinSlot.panel, .popover])
    func lightDiagramEdges(slot: SkinSlot) throws {
        let face = try #require(SkinTable.parchment.faces[slot])
        let lightColors = try Self.lightColors()
        for variable in Self.diagramEdges {
            let color = PageColors.lightDiagramEdges[variable] ?? lightColors[variable]
            let edge = try #require(color, "entry.css has no --\(variable)")
            #expect(Contrast.ratio(edge, face.ground) >= 3, "\(slot) --\(variable)")
        }
    }

    @Test("Only a light painted page gets the darker diagram colors")
    func diagramEdgesOnlyWhenLight() {
        let light = PageColors(text: 0x342010, muted: 0x4F3820, link: 0x7A2410, isDark: false)
        let dark = PageColors(text: 0xFFF4DC, muted: 0xDCC8AA, link: 0xFFD27A, isDark: true)
        #expect(light.stylesheet.contains("--outline-4:#676200!important;"))
        #expect(!dark.stylesheet.contains("--outline-4"))
    }

    @Test("White text reads on every trait, rarity and size chip", arguments: Self.chips)
    func chipText(variable: String) throws {
        let chip = try #require(try Self.lightColors()[variable], "entry.css has no --\(variable)")
        #expect(Contrast.ratio(0xFFFFFF, chip) >= Contrast.readable)
    }

    @Test("The stylesheet's light colors are read from its first :root block")
    func readsVariables() throws {
        let colors = Self.colors(in: ":root {\n    --text: #1c1c1c;\n    --panel: rgba(1, 2, 3, 0.1);\n}\n"
            + "@media (prefers-color-scheme: dark) { :root { --text: #e8e2d8; } }")
        #expect(colors == ["text": 0x1C1C1C])
    }

    static let chips = ["trait", "uncommon", "rare", "unique", "size"]

    /// The diagrams' lines, bars and markers, which need 3:1 (WCAG 1.4.11); the areas' fills are bounded by outlines.
    static let diagramEdges = [
        "outline-1", "outline-2", "outline-3", "outline-4", "outline-5", "area-origin", "detection-hide",
        "detection-found", "degree-critical-success", "degree-success", "degree-failure", "degree-critical-failure"
    ]

    /// The six-digit colors of `entry.css`'s light `:root` block, by variable name without its dashes.
    private static func lightColors() throws -> [String: HexColor] {
        let url = try #require(EntryWebView.stylesheet)
        return colors(in: try String(contentsOf: url, encoding: .utf8))
    }

    private static func colors(in css: String) -> [String: HexColor] {
        guard let root = css.range(of: ":root {"), let end = css[root.upperBound...].range(of: "}") else { return [:] }
        let block = css[root.upperBound..<end.lowerBound]
        var colors: [String: HexColor] = [:]
        for match in block.matches(of: /--([a-z0-9-]+):\s*#([0-9a-fA-F]{6});/) {
            colors[String(match.1)] = UInt32(match.2, radix: 16).map { HexColor($0) }
        }
        return colors
    }
}

import ArtPieces
import BattleCards
import FieldGuideKit
import Foundation
import ImageIO
import PaintedSkins
import Testing
import UniformTypeIdentifiers
@testable import FieldGuideUI

@Suite("Painted skins")
@MainActor
struct AppSkinTests {
    @Test("Each system wears its game's skin")
    func games() {
        #expect(AppSkins.game(of: .pathfinder) == .pathfinder)
        #expect(AppSkins.game(of: .starfinder) == .starfinder)
    }

    @Test("Unset, the style is Painted")
    func standard() {
        #expect(AppSkins.style.key == "style")
        #expect(AppSkins.style.standard == .painted)
    }

    @Test("Flat draws battle cards without the Rexard art; Painted keeps theirs")
    func cardArt() {
        let pieces = CardArtPieces(folder: URL(fileURLWithPath: "/cards"))
        #expect(AppSkins.cardArt(.flat, pieces: pieces).folder == nil)
        #expect(AppSkins.cardArt(.painted, pieces: pieces).folder == pieces.folder)
    }

    @Test("The art lives in the data folder's SkinArt")
    func artFolder() {
        let data = DataLocation(folder: URL(fileURLWithPath: "/data"))
        #expect(data.skinArt.path == "/data/SkinArt")
    }

    @Test("Without the art, Painted shows Flat and Style isn't offered")
    func missingArt() throws {
        let data = try Self.data(with: [])
        let art = AppSkins.art(in: data)
        #expect(AppSkins.catalog.completeSkins(in: art).isEmpty)
        #expect(AppSkins.catalog.skin(.painted, for: .pathfinder, art: art).id == .flat)
        #expect(!AppSkins.offersStyle(in: data))
    }

    @Test("With every piece, Painted wears the game's skin and Flat stays flat", arguments: SkinGame.allCases)
    func completeArt(game: SkinGame) throws {
        let names = try SkinArtManifest.pieces(groups: [.levels], adding: []).map(\.name)
        let data = try Self.data(with: names)
        let art = AppSkins.art(in: data)
        #expect(AppSkins.offersStyle(in: data))
        let expected: SkinID = game == .pathfinder ? .parchment : .starship
        #expect(AppSkins.catalog.skin(.painted, for: game, art: art).id == expected)
        #expect(AppSkins.catalog.skin(.flat, for: game, art: art).id == .flat)
    }

    @Test("A page in Flat gets no stylesheet; a painted one the panel's ink, with its name hidden and its glyph kept")
    func pageStyle() throws {
        let names = try SkinArtManifest.pieces(groups: [.levels], adding: []).map(\.name)
        let art = AppSkins.art(in: try Self.data(with: names))
        #expect(AppSkins.catalog.skin(.flat, for: .pathfinder, art: art).pageStyle == nil)
        let painted = AppSkins.catalog.skin(.painted, for: .starfinder, art: art)
        let style = try #require(painted.pageStyle)
        #expect(style.contains("--text:#"))
        #expect(style.contains(".entry-header h1{font-size:0;letter-spacing:0;visibility:hidden}"))
        #expect(style.contains(
            ".entry-header h1 .action-glyph{font-size:calc(25px * var(--text-scale));visibility:visible}"))
        #expect(painted.peekStyle?.contains("h1") == false)
    }

    @Test("Page colors become CSS variables that win over the app's stylesheet")
    func stylesheet() {
        let colors = PageColors(text: 0x112233, muted: 0x445566, link: 0xAA0000, isDark: true)
        #expect(colors.stylesheet == ":root{--text:#112233!important;--muted:#445566!important;"
            + "--link:#AA0000!important;--rule:#445566!important;--panel:transparent!important;"
            + "color-scheme:dark!important}")
    }

    /// A data folder whose skin art has a dark one-pixel PNG for each name.
    static func data(with names: [String]) throws -> DataLocation {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let data = DataLocation(folder: folder)
        try write(names, in: data.skinArt)
        return data
    }

    /// A dark one-pixel PNG for each name, in a new folder.
    private static func write(_ names: [String], in folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let context = try #require(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(gray: 0.1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        let pixel = try #require(context.makeImage())
        for name in names {
            let url = folder.appendingPathComponent("\(name).png") as CFURL
            let destination = try #require(CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString,
                                                                           1, nil))
            CGImageDestinationAddImage(destination, pixel, nil)
            #expect(CGImageDestinationFinalize(destination))
        }
    }
}

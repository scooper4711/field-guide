#if os(macOS)
import AppKit
import FieldGuideKit
import FieldGuideSkins
import PaintedSkins
import SwiftUI
import Testing
@testable import FieldGuideUI

@Suite("Empty screens in the painted look")
@MainActor
struct EmptyScreenTests {
    @Test("An empty page is painted to its edges, not only behind its text")
    func fillsThePage() throws {
        let page = ContentUnavailableView("Choose an Entry", systemImage: "book").emptySkinScreen()
        let picture = try Self.picture(of: page.environment(\.skin, try Self.parchment()))
        let corner = try #require(picture.colorAt(x: 5, y: 5))
        #expect(corner.alphaComponent > 0.9)
        #expect(corner.brightnessComponent < 0.4)
    }

    @Test("On a light screen, No Results is light on the dark painted list")
    func noResultsIsReadable() throws {
        let store = try Self.storeWithOneEntry()
        store.category = .feats
        store.query.text = "zzzz"
        #expect(store.results.isEmpty)
        let list = EntryListView(selection: .constant(nil)).environment(store)
            .environment(ArtModel(data: store.data, store: nil))
        let picture = try Self.picture(of: list.environment(\.skin, try Self.parchment()))
        // The text is in the middle of the list; around it is only the background.
        let brightest = (100..<300).flatMap { column in
            (180..<320).compactMap { row in picture.colorAt(x: column, y: row)?.brightnessComponent }
        }.max()
        #expect(try #require(brightest) > 0.6)
    }

    private static func parchment() throws -> Skin {
        let names = try SkinArtManifest.pieces(groups: [.levels], adding: []).map(\.name)
        let art = AppSkins.art(in: try AppSkinTests.data(with: names))
        return AppSkins.catalog.skin(.painted, for: .pathfinder, art: art)
    }

    /// The view drawn on a light screen, 400 points wide and 500 high, a pixel to a point.
    private static func picture(of view: some View) throws -> NSBitmapImageRep {
        let size = NSSize(width: 400, height: 500)
        let hosting = NSHostingView(rootView: view)
        hosting.appearance = NSAppearance(named: .aqua)
        hosting.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        let picture = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
            bitsPerPixel: 0))
        hosting.cacheDisplay(in: hosting.bounds, to: picture)
        return picture
    }

    private static func storeWithOneEntry() throws -> CatalogStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Catalog-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = DataLocation(folder: folder)
        let database = try SQLiteDatabase(url: data.catalog, readOnly: false)
        try database.execute("""
            CREATE TABLE entries (id TEXT, system TEXT, category TEXT, name TEXT, level INTEGER, subtitle TEXT,
                                  image TEXT, facets TEXT, html TEXT, details TEXT, sort_name TEXT);
            INSERT INTO entries VALUES ('feat', 'pf2e', 'feats', 'Toughness', 1, '', '', '{}', '', '', 'Toughness');
            """)
        let store = CatalogStore(data: data)
        store.system = .pathfinder
        return store
    }
}
#endif

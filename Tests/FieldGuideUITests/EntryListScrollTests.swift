#if os(macOS)
import AppKit
import FieldGuideKit
import SwiftUI
import Testing
@testable import FieldGuideUI

@Suite("The list shows the chosen entry's row", .serialized)
@MainActor
struct EntryListScrollTests {
    @Test("An entry chosen elsewhere in the category shows", arguments: [0, 60, 300, 301, 599])
    func sameCategory(index: Int) async throws {
        let list = try await ListWindow()
        list.model.selection = "feat-\(index)"
        #expect(try await list.showsSelectedRow())
    }

    @Test("An entry opened from another category shows", arguments: [0, 60, 300, 599])
    func otherCategory(index: Int) async throws {
        let list = try await ListWindow()
        list.model.selection = "feat-400"
        #expect(try await list.showsSelectedRow())
        #expect(list.store.reveal("spell-\(index)"))
        list.model.selection = "spell-\(index)"
        #expect(try await list.showsSelectedRow())
    }

    @Test("A row that already shows doesn't make the list jump")
    func visibleRow() async throws {
        let list = try await ListWindow()
        list.model.selection = "feat-300"
        #expect(try await list.showsSelectedRow())
        let offset = try list.offset()
        list.model.selection = "feat-299"
        #expect(try await list.showsSelectedRow())
        #expect(try list.offset() == offset)
    }
}

@MainActor @Observable
private final class ListModel {
    var selection: String?
}

private struct ListPage: View {
    @Bindable var model: ListModel

    var body: some View {
        NavigationSplitView {
            Text("Categories")
        } detail: {
            EntryListView(selection: $model.selection)
        }
    }
}

/// The entry list in a window, over a catalog of 600 feats and 600 spells.
@MainActor
private final class ListWindow {
    let model = ListModel()
    let store: CatalogStore
    private let window: NSWindow

    init() async throws {
        store = try Self.longStore()
        store.category = .feats
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700),
                          styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let art = ArtModel(data: store.data, store: nil)
        window.contentView = NSHostingView(rootView: ListPage(model: model).environment(store).environment(art))
        window.orderFront(nil)
        try await Task.sleep(for: .milliseconds(500))
    }

    isolated deinit {
        window.close()
    }

    /// Whether the selected row comes to lie inside the list, clear of its bars.
    func showsSelectedRow() async throws -> Bool {
        try await Task.sleep(for: .seconds(1))
        let table = try table()
        guard let scroll = table.enclosingScrollView, table.selectedRow >= 0 else { return false }
        let row = table.rect(ofRow: table.selectedRow)
        let bounds = scroll.contentView.bounds
        return row.minY >= bounds.minY + scroll.contentInsets.top - 1
            && row.maxY <= bounds.maxY - scroll.contentInsets.bottom + 1
    }

    func offset() throws -> CGFloat {
        let table = try table()
        return try #require(table.enclosingScrollView).contentView.bounds.minY
    }

    private func table() throws -> NSTableView {
        func tables(in view: NSView) -> [NSTableView] {
            (view as? NSTableView).map { [$0] } ?? view.subviews.flatMap(tables)
        }
        let content = try #require(window.contentView)
        return try #require(tables(in: content).first)
    }

    private static func longStore() throws -> CatalogStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Catalog-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = DataLocation(folder: folder)
        let database = try SQLiteDatabase(url: data.catalog, readOnly: false)
        try database.execute("""
            CREATE TABLE entries (id TEXT, system TEXT, category TEXT, name TEXT, level INTEGER, subtitle TEXT,
                                  image TEXT, facets TEXT, html TEXT, details TEXT, sort_name TEXT);
            WITH RECURSIVE numbers(n) AS (SELECT 0 UNION ALL SELECT n + 1 FROM numbers WHERE n < 599)
            INSERT INTO entries SELECT kind || '-' || n, 'pf2e', kind || 's', printf('Entry %03d', n), 1, 'Level 1',
                                       '', '{}', '', '', printf('Entry %03d', n)
            FROM numbers, (SELECT 'feat' AS kind UNION SELECT 'spell');
            """)
        let store = CatalogStore(data: data)
        store.system = .pathfinder
        return store
    }
}
#endif

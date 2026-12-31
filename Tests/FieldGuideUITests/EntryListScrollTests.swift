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

    @Test("A row picked in the list, though partly cut off, doesn't move the list")
    func pickedRow() async throws {
        let list = try await ListWindow()
        list.model.selection = "feat-300"
        #expect(try await list.showsSelectedRow())
        let offset = try await list.pickRowCutOffAtTheTop()
        #expect(list.model.selection != "feat-300")
        #expect(try list.offset() == offset)
    }

    // Moving the rows of one list from a few matches to thousands of entries froze the Mac app for a minute (#307). It
    // doesn't where nobody is logged in, as on the CI Macs, so this looks at what prevents it, not at the time.
    @Test("A list that grows or is sorted anew is a new one, and a shorter one stays, with its rows' pictures")
    func newListWhenItGrows() async throws {
        let list = try await ListWindow()
        let store = list.store
        try await list.expectSameTable(rows: 1) { store.query.text = "Entry 450" }
        try await list.expectNewTable(rows: 16) { store.query.text = "Entry 45" }
        try await list.expectNewTable(rows: 600) { store.query.text = "" }
        try await list.expectSameTable(rows: 0) { store.query.minimumLevel = 2 }
        try await list.expectNewTable(rows: 600) { store.query.minimumLevel = nil }
        try await list.expectNewTable(rows: 600) { store.query.sort = .level }
    }

    @Test("A new list has the keyboard when the old one had it, so the arrow keys go on working")
    func newListKeepsTheKeyboard() async throws {
        let list = try await ListWindow()
        try await list.giveListTheKeyboard()
        try await list.expectNewTable(rows: 600) { list.store.query.sort = .level }
        #expect(try await list.listHasKeyboard())
        try await list.expectNewTable(rows: 600) { list.store.query.sort = .name }
        #expect(try await list.listHasKeyboard())
    }

    @Test("Clearing a search leaves the keyboard in the search field")
    func clearedSearchKeepsTheKeyboard() async throws {
        let list = try await ListWindow()
        try await list.giveListTheKeyboard()
        try await list.expectSameTable(rows: 1) { list.store.query.text = "Entry 450" }
        let field = try list.giveSearchFieldTheKeyboard()
        try await list.expectNewTable(rows: 600) { list.store.query.text = "" }
        try await Task.sleep(for: .seconds(1))
        #expect(field.currentEditor() != nil)
    }

    @Test("The chosen entry shows again when the search that found it is cleared")
    func chosenEntryAfterASearch() async throws {
        let list = try await ListWindow()
        list.store.query.text = "Entry 450"
        #expect(try await list.shows(rows: 1))
        try list.pick(row: 0)
        #expect(try await list.selects("feat-450"))
        list.store.query.text = ""
        #expect(try await list.shows(rows: 600))
        #expect(try await list.showsSelectedRow())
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
        try #require(await wait { self.tables.first?.numberOfRows ?? 0 > 0 })
    }

    isolated deinit {
        window.close()
    }

    /// Whether the selected row comes to lie inside the list, clear of its bars. A second first, so a list that moves
    /// when it shouldn't has moved.
    func showsSelectedRow() async throws -> Bool {
        try await Task.sleep(for: .seconds(1))
        return try await wait { self.isSelectedRowClear }
    }

    private var isSelectedRowClear: Bool {
        guard let table = tables.first, let scroll = table.enclosingScrollView, table.selectedRow >= 0
        else { return false }
        let row = table.rect(ofRow: table.selectedRow)
        let bounds = scroll.contentView.bounds
        return row.minY >= bounds.minY + scroll.contentInsets.top - 1
            && row.maxY <= bounds.maxY - scroll.contentInsets.bottom + 1
    }

    /// Picks, as a click does, the row under the top bar's edge; the list's offset before that.
    func pickRowCutOffAtTheTop() async throws -> CGFloat {
        let table = try table()
        let scroll = try #require(table.enclosingScrollView)
        let edge = scroll.contentView.bounds.minY + scroll.contentInsets.top
        let row = table.row(at: CGPoint(x: 10, y: edge - 80))
        let cutOff = table.rect(ofRow: row).midY - scroll.contentInsets.top
        scroll.contentView.scroll(to: CGPoint(x: 0, y: cutOff))
        scroll.reflectScrolledClipView(scroll.contentView)
        try await Task.sleep(for: .milliseconds(500))
        let before = scroll.contentView.bounds.minY
        let selection = model.selection
        table.selectRowIndexes([table.row(at: CGPoint(x: 10, y: before + scroll.contentInsets.top))],
                               byExtendingSelection: false)
        try await Task.sleep(for: .seconds(1))
        _ = try await wait { self.model.selection != selection }
        return before
    }

    func shows(rows: Int) async throws -> Bool {
        try await wait { self.tables.first?.numberOfRows == rows }
    }

    func expectSameTable(rows: Int, at step: SourceLocation = #_sourceLocation, after change: () -> Void) async throws {
        let before = try table()
        change()
        #expect(try await shows(rows: rows), sourceLocation: step)
        #expect(try table() === before, sourceLocation: step)
    }

    func expectNewTable(rows: Int, at step: SourceLocation = #_sourceLocation, after change: () -> Void) async throws {
        let before = try table()
        change()
        let isNew = try await wait { self.tables.contains { $0.numberOfRows == rows && $0 !== before } }
        #expect(isNew, sourceLocation: step)
    }

    /// Gives the list the keyboard, as a click in it does: after the `Task` in which `TableBehind` finds the table.
    func giveListTheKeyboard() async throws {
        await Task {}.value
        let table = try table()
        try #require(window.makeFirstResponder(table))
        try #require(window.firstResponder === table)
    }

    func listHasKeyboard() async throws -> Bool {
        try await wait { self.tables.first.map { self.window.firstResponder === $0 } ?? false }
    }

    /// Puts a text field in the window, as the search field is, and the keyboard in it.
    func giveSearchFieldTheKeyboard() throws -> NSTextField {
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        try #require(window.contentView).addSubview(field)
        try #require(window.makeFirstResponder(field))
        try #require(field.currentEditor() != nil)
        return field
    }

    /// Picks a row, as a click does.
    func pick(row: Int) throws {
        try table().selectRowIndexes([row], byExtendingSelection: false)
    }

    func selects(_ id: String) async throws -> Bool {
        try await wait { self.model.selection == id }
    }

    func offset() throws -> CGFloat {
        let table = try table()
        return try #require(table.enclosingScrollView).contentView.bounds.minY
    }

    private func table() throws -> NSTableView {
        try #require(tables.first)
    }

    private var tables: [NSTableView] {
        func tables(in view: NSView) -> [NSTableView] {
            (view as? NSTableView).map { [$0] } ?? view.subviews.flatMap(tables)
        }
        return window.contentView.map(tables) ?? []
    }

    /// Waits until `isTrue`, for half a minute at most: a busy Mac draws a window late. False if it never is.
    private func wait(until isTrue: () -> Bool) async throws -> Bool {
        for _ in 0..<600 where !isTrue() { try await Task.sleep(for: .milliseconds(50)) }
        return isTrue()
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

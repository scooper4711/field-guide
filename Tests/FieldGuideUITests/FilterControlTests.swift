import FieldGuideKit
import Testing
@testable import FieldGuideUI

@Suite("Filter controls")
@MainActor
struct FilterControlTests {
    @Test("Up to 5 values are pills, 6 to 12 a menu, more a token field", arguments: [
        (0, FacetControl.pills), (5, .pills), (6, .menu), (12, .menu), (13, .tokenField), (245, .tokenField)
    ])
    func kinds(count: Int, kind: FacetControl) {
        #expect(FacetControl.kind(valueCount: count) == kind)
    }

    @Test("Suggestions start with the typed text first, then contain it, without the chosen ones, six at most")
    func suggestions() {
        let traits = ["Consumable", "Magical", "Manipulate", "Primal", "Talisman", "Agile"]
        #expect(FacetTokenField.suggestions(for: "ma", among: traits, leaving: []) ==
                ["Magical", "Manipulate", "Consumable", "Primal", "Talisman"])
        #expect(FacetTokenField.suggestions(for: " MA ", among: traits, leaving: ["Magical"]) ==
                ["Manipulate", "Consumable", "Primal", "Talisman"])
        #expect(FacetTokenField.suggestions(for: "", among: traits, leaving: []).isEmpty)
        let many = (1...20).map { "Trait \($0)" }
        #expect(FacetTokenField.suggestions(for: "trait", among: many, leaving: []).count == 6)
    }

    @Test("A menu's label is Any, the one value chosen, or how many are")
    func menuLabel() {
        #expect(FacetMenu.label(chosen: []) == "Any")
        #expect(FacetMenu.label(chosen: ["Medium"]) == "Medium")
        #expect(FacetMenu.label(chosen: ["Medium", "Small"]) == "2 Chosen")
    }

    @Test("Facets with a token field come last; the rest keep their order")
    func order() throws {
        let store = try FilterViewTests.store()
        // Rarity has 4 values (pills), size 8 (a menu), traits 16 (a field); source has none.
        #expect(FacetControl.ordered([.rarity, .traits, .source, .size], options: store.options) ==
                [.rarity, .size, .traits])
    }

    @Test("A level range's ends can meet but not cross", arguments: [
        (5, 0...5, 5...20), (0, 0...0, 0...20), (20, 0...20, 20...20),
        // Outside the range, as after switching to a system whose levels end sooner.
        (25, 0...20, 20...20), (-3, 0...0, 0...20)
    ])
    func levelBounds(level: Int, lower: ClosedRange<Int>, upper: ClosedRange<Int>) {
        #expect(LevelBounds.lowerChoices(in: 0...20, upper: level) == lower)
        #expect(LevelBounds.upperChoices(in: 0...20, lower: level) == upper)
    }

    @Test("Toggling a value chooses it, then unchooses it")
    func toggles() throws {
        let store = try CatalogStoreTests.store()
        store.toggle("Common", of: .rarity)
        #expect(store.query.chosen[.rarity] == ["Common"])
        store.toggle("Common", of: .rarity)
        #expect(store.query.chosen[.rarity] == [] && !store.query.isFiltered)
    }

    @Test("Traits and sources read as one of them")
    func singular() {
        #expect(Facet.traits.singular == "trait" && Facet.source.singular == "source")
        #expect(Facet.tradition.singular == "tradition")
    }
}

#if os(macOS)
import AppKit
import PaintedSkins
import SwiftUI

@Suite("The filter popover", .serialized)
@MainActor
struct FilterViewTests {
    @Test("Draws a facet of each size, with All or Any for traits",
          arguments: [FilterPresentation.popover, .centeredSheet, .fullSheet])
    func draws(presentation: FilterPresentation) async throws {
        let store = try Self.store()
        store.toggle("Trait 3", of: .traits)
        store.toggle("Large", of: .size)
        let view = FilterView(presentation: presentation).environment(store)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 700), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let hosting = NSHostingView(rootView: view)
        window.contentView = hosting
        window.orderFront(nil)
        try await Task.sleep(for: .milliseconds(500))
        #expect(hosting.fittingSize.height > 200)
        #expect(hosting.fittingSize.height <= FilterView.maximumHeight + 1)
        #expect(store.results.count == 1)
        window.close()
    }

    @Test("The count bar keeps its height when Clear Filters shows, flat and painted")
    func countBarHeight() throws {
        let store = try Self.store()
        for skin in [Skin.flat, try EmptyScreenTests.parchment()] {
            store.query = EntryQuery()
            let unfiltered = Self.countBarHeight(store: store, skin: skin)
            store.toggle("Large", of: .size)
            #expect(store.query.isFiltered && unfiltered > 0)
            #expect(Self.countBarHeight(store: store, skin: skin) == unfiltered)
        }
    }

    private static func countBarHeight(store: CatalogStore, skin: Skin) -> CGFloat {
        let bar = CountBar().environment(store).environment(\.skin, skin).frame(width: 320)
        return NSHostingView(rootView: bar).fittingSize.height
    }

    @Test("A token field with text typed shows its suggestions")
    func suggests() async throws {
        let store = try Self.store()
        store.toggle("Trait 1", of: .traits)
        let field = FacetTokenField(facet: .traits, values: store.options.values(of: .traits), typed: "trait 1")
            .environment(store).frame(width: 340)
        let hosting = NSHostingView(rootView: field)
        let empty = NSHostingView(rootView: FacetTokenField(facet: .traits, values: store.options.values(of: .traits))
            .environment(store).frame(width: 340))
        // Trait 10 to 14 are suggested under the field, so it grows.
        #expect(hosting.fittingSize.height > empty.fittingSize.height + 60)
    }

    @Test("A view wider than a row gets the row's width, and so does the layout")
    func flowCapsWideViews() {
        var measured = CGSize.zero
        let flow = FlowLayout { Text(String(repeating: "Scrambling the Tribes ", count: 6)).lineLimit(1) }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { measured = $0 }
            .frame(width: 300)
        let hosting = NSHostingView(rootView: flow)
        hosting.frame = NSRect(x: 0, y: 0, width: 300, height: 100)
        hosting.layoutSubtreeIfNeeded()
        #expect(measured.width <= 300 && measured.width > 200)
    }

    /// Fifteen bestiary creatures: four rarities, eight sizes and fifteen traits, one each and Common for all.
    static func store() throws -> CatalogStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Catalog-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = DataLocation(folder: folder)
        let database = try SQLiteDatabase(url: data.catalog, readOnly: false)
        let sizes = ["Tiny", "Small", "Medium", "Large", "Huge", "Gargantuan", "Colossal", "Vast"]
        let rows = (0..<15).map { index in
            let facets = #"{"rarity":["\#(["Common", "Uncommon", "Rare", "Unique"][index % 4])"],"#
                + #""size":["\#(sizes[index % 8])"],"traits":["Trait \#(index)","Common"]}"#
            return "('c\(index)', 'pf2e', 'bestiary', 'Creature \(index)', \(index), 'Creature', '', '\(facets)', "
                + "'', '', 'Creature \(index)')"
        }
        try database.execute("""
            CREATE TABLE entries (id TEXT, system TEXT, category TEXT, name TEXT, level INTEGER, subtitle TEXT,
                                  image TEXT, facets TEXT, html TEXT, details TEXT, sort_name TEXT);
            CREATE VIRTUAL TABLE search USING fts5(name, text);
            INSERT INTO entries VALUES \(rows.joined(separator: ", "));
            """)
        let store = CatalogStore(data: data)
        store.system = .pathfinder
        store.category = .bestiary
        return store
    }
}
#endif

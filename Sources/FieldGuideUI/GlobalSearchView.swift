import FieldGuideKit
import SwiftUI

/// The matches of the search across every category, grouped by category: a match opens its entry, Show All its
/// category's list searched the same way.
struct GlobalSearchResults: View {
    @Environment(CatalogStore.self) private var store
    @Binding var selection: String?
    let opened: () -> Void
    let showedAll: () -> Void

    var body: some View {
        // Painted like a category's list.
        List { GlobalSearchRows(selection: $selection, opened: opened, showedAll: showedAll) }
            .listStyle(.plain)
            .noMatchesOverlay(isSearching: true)
            .skinScreen()
    }
}

/// The matches as a list's rows, under the switch that searches the entries' text too.
struct GlobalSearchRows: View {
    @Environment(CatalogStore.self) private var store
    @Binding var selection: String?
    let opened: () -> Void
    let showedAll: () -> Void

    var body: some View {
        @Bindable var store = store
        Section {
            Toggle("Search Text Too", isOn: $store.globalQuery.searchesText)
        }
        ForEach(store.globalResults) { group in
            Section(group.category.title) {
                ForEach(group.entries) { entry in
                    Button { open(entry) } label: {
                        EntryRow(entry: entry, images: store.data.images)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .entryRow(selection == entry.id ? .selected : .waiting)
                }
                if group.total > group.entries.count {
                    Button("Show All \(group.total.formatted())") { showAll(group.category) }
                }
            }
        }
    }

    private func open(_ entry: EntrySummary) {
        store.category = entry.category
        selection = entry.id
        opened()
    }

    /// The category's list with the same search, and the sidebar back to the categories.
    private func showAll(_ category: EntryCategory) {
        let search = store.globalQuery
        store.category = category
        store.query = EntryQuery(text: search.text, searchesText: search.searchesText)
        store.globalQuery.text = ""
        showedAll()
    }
}

private struct NoMatchesOverlay: ViewModifier {
    @Environment(CatalogStore.self) private var store
    let isSearching: Bool

    func body(content: Content) -> some View {
        content.overlay {
            if isSearching, store.globalResults.isEmpty {
                ContentUnavailableView.search(text: store.globalQuery.text)
            }
        }
    }
}

extension View {
    /// Says over the list, while searching everything, that nothing matches.
    func noMatchesOverlay(isSearching: Bool) -> some View {
        modifier(NoMatchesOverlay(isSearching: isSearching))
    }
}

#if os(iOS)
/// Search Everything on an iPhone: the matches in a sheet over the list, put away when one is opened.
struct SearchEverythingSheet: View {
    @Environment(CatalogStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: String?
    /// Shows the iPhone's screen for what was opened: the entry, or the list for Show All.
    let show: (NavigationSplitViewColumn) -> Void
    @State private var isSearching = true

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Group {
                if store.globalQuery.text.isEmpty {
                    ContentUnavailableView("Search Everything", systemImage: "magnifyingglass",
                                           description: Text("Find spells, creatures, items and rules by name."))
                        .emptySkinScreen()
                } else {
                    GlobalSearchResults(selection: $selection, opened: { close(showing: .detail) },
                                        showedAll: { close(showing: .content) })
                }
            }
            .searchable(text: $store.globalQuery.text, isPresented: $isSearching,
                        placement: .navigationBarDrawer(displayMode: .always), prompt: "Search Everything")
            .navigationTitle("Search Everything")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func close(showing column: NavigationSplitViewColumn) {
        show(column)
        dismiss()
    }
}
#endif

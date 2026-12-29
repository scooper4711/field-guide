import FieldGuideKit
import PaintedSkins
import SwiftUI

/// The current category's entries: search, filters, sort and the matching count.
struct EntryListView: View {
    @Environment(CatalogStore.self) private var store
    @Binding var selection: String?
    private static let scrollPasses = 6
    @State private var showsFilters = false
    /// The entry last picked in the list itself.
    @State private var chosenInList: String?
    /// How often a search or filter was cleared, or the whole list sorted anew.
    @State private var returns = 0
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        @Bindable var store = store
        ScrollViewReader { reader in
            list(store: store)
                // A new list for each search, filter and order. The Mac's list would move from the old rows to the new
                // ones, making a view for every row between those that show: most of a minute for the Bestiary (#307).
                .id(store.query)
                .task(id: Showing(selection: selection, returns: returns)) { await showSelection(with: reader) }
        }
        .onChange(of: store.query) { _, query in
            // Back to all entries, the list starts at its top: the chosen entry is looked up again.
            guard query.matchesEverything else { return }
            chosenInList = nil
            returns += 1
        }
        .searchable(text: $store.query.text, prompt: store.query.searchesText ? "Search text" : "Search names")
        .navigationTitle(store.category?.title ?? "")
        .toolbar { toolbar }
        .safeAreaInset(edge: Self.countEdge) { CountBar() }
    }

    /// What the list scrolls for: another entry, or the way back from a search.
    private struct Showing: Equatable {
        let selection: String?
        let returns: Int
    }

    /// Scrolls to an entry chosen elsewhere, such as a link's Open, as far as it takes for its row to show. A list
    /// only estimates the heights of rows that haven't shown, so the row can move as the rows around it are laid
    /// out: it is scrolled to again until they have settled. It also happens when the list appears again, as after Back
    /// on an iPhone, where the list was covered when the entry was opened.
    private func showSelection(with reader: ScrollViewProxy) async {
        guard selection != chosenInList else { return }
        chosenInList = nil
        guard let selection else { return }
        for _ in 0..<Self.scrollPasses {
            guard !Task.isCancelled else { return }
            reader.scrollTo(selection)
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private func list(store: CatalogStore) -> some View {
        List(selection: Binding(get: { selection }, set: { choose($0) })) {
            if let order = store.category?.sectionOrder {
                ForEach(EntryGroup.bySection(store.results, order: order)) { group in
                    Section(group.title) { rows(group.entries) }
                }
            } else {
                rows(store.results)
            }
        }
        .listStyle(.plain)
        // On the list's painted background, in its colors.
        .overlay {
            if store.results.isEmpty, !store.entries.isEmpty {
                ContentUnavailableView.search
            }
        }
        .skinScreen()
    }

    /// A row the reader picks is already showing, so the list stays where it is.
    private func choose(_ id: String?) {
        chosenInList = id
        selection = id
    }

    private func rows(_ entries: [EntrySummary]) -> some View {
        ForEach(entries) { entry in
            EntryRow(entry: entry, images: store.data.images)
                .entryRow(selection == entry.id ? .selected : .waiting)
                .tag(entry.id)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        @Bindable var store = store
        // The sidebar is hidden in portrait, so the system switch is here too; an iPhone, short of room, has it on
        // the categories screen only.
        if !showsOneColumn {
            ToolbarItem(placement: .navigation) {
                Picker("System", selection: $store.system) {
                    ForEach(GameSystem.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            }
        }
        ToolbarItemGroup {
            Menu {
                Toggle("Search Text Too", isOn: $store.query.searchesText)
                if store.category?.hasLevels == true {
                    Picker("Sort", selection: $store.query.sort) {
                        Text("By Name").tag(EntryQuery.Sort.name)
                        Text("By Level").tag(EntryQuery.Sort.level)
                    }
                }
            } label: {
                Label("Options", systemImage: "arrow.up.arrow.down")
            }
            Button {
                showsFilters = true
            } label: {
                Label("Filters", systemImage: store.query.isFiltered
                      ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
            .modifier(FiltersPresentation(isPresented: $showsFilters, showsOneColumn: showsOneColumn, store: store))
        }
    }

    /// iOS puts the search field at the bottom, where it would cover the count, so there the count is at the top.
    private static var countEdge: VerticalEdge {
        #if os(iOS)
        .top
        #else
        .bottom
        #endif
    }
}

/// How many entries the list shows, with Clear Filters while filters narrow it.
struct CountBar: View {
    @Environment(CatalogStore.self) private var store

    var body: some View {
        HStack {
            Text("\(store.results.count.formatted()) of \(store.entries.count.formatted())")
                .foregroundStyle(.secondary)
            Spacer()
            // Keeps its room while hidden, so the list doesn't move when a filter is set or cleared.
            Button("Clear Filters") { store.query = EntryQuery() }
                .skinButton(.plain) { $0.buttonStyle(.bordered) }
                .controlSize(.small)
                .opacity(store.query.isFiltered ? 1 : 0)
                .disabled(!store.query.isFiltered)
                .accessibilityHidden(!store.query.isFiltered)
        }
        .font(.footnote)
        .padding(.horizontal)
        .padding(.vertical, 4)
        // Kept to the bar: reaching into the safe area, at the top it would cover the category's title.
        .skinBar { $0.background(.bar, ignoresSafeAreaEdges: []) }
        // A painted bar runs its face under the safe area, which would cover the title too.
        .clipped()
    }
}

/// One entry in the list: its image, name and subtitle.
struct EntryRow: View {
    let entry: EntrySummary
    let images: URL

    var body: some View {
        HStack(spacing: 10) {
            Thumbnail(path: entry.image, images: images, placeholder: entry.category.symbol)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.body)
                Text(entry.subtitle).font(.caption).skinInk(.secondary) { $0.foregroundStyle(.secondary) }
            }
        }
    }
}

/// A stored image, a creature's or item's art from the user's PDFs, or a symbol when there is none.
struct Thumbnail: View {
    nonisolated static let creaturePrefix = "creature/"
    let path: String
    let images: URL
    let placeholder: String

    var body: some View {
        if path.hasPrefix(Self.creaturePrefix) {
            CreatureThumbnail(key: String(path.dropFirst(Self.creaturePrefix.count)), placeholder: placeholder)
        } else if let item = ItemArtPath(path: path) {
            ItemThumbnail(item: item, images: images, placeholder: placeholder)
        } else {
            StoredThumbnail(path: path, images: images, placeholder: placeholder)
        }
    }
}

/// A stored image, or a symbol when there is none.
struct StoredThumbnail: View {
    let path: String
    let images: URL
    let placeholder: String

    var body: some View {
        let file = images.appendingPathComponent(path, isDirectory: false) // no file-system check per row (#205)
        if let image = ImageCache.shared.image(at: file, isEmpty: path.isEmpty) {
            image.resizable().scaledToFit()
        } else {
            Image(systemName: placeholder)
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }
}

/// An item's art from the user's decks, drawn small; its stored icon until then, or without art.
struct ItemThumbnail: View {
    let item: ItemArtPath
    let images: URL
    let placeholder: String
    @Environment(ArtModel.self) private var pdfArt
    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: displayScale).resizable().scaledToFit()
            } else {
                StoredThumbnail(path: item.fallback, images: images, placeholder: placeholder)
            }
        }
        .task(id: "\(item.path)#\(pdfArt.catalog.art.count)") {
            image = await pdfArt.picture(forItem: item, maxPixels: Int(40 * displayScale))
        }
    }
}

/// A creature's art from the user's PDFs, drawn small; its category's symbol until then, or without art.
struct CreatureThumbnail: View {
    let key: String
    let placeholder: String
    @Environment(ArtModel.self) private var pdfArt
    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: displayScale).resizable().scaledToFit()
            } else {
                Image(systemName: placeholder).font(.title3).foregroundStyle(.secondary)
            }
        }
        .task(id: "\(key)#\(pdfArt.catalog.art.count)#\(pdfArt.artChoiceTag(forCreature: key))") {
            image = await pdfArt.picture(forCreature: key, maxPixels: Int(40 * displayScale))
        }
    }
}

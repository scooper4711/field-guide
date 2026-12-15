import AppNotices
import FieldGuideKit
import PaintedSkins
import SwiftUI

/// The categories under the system switch, or, while searching everything, the matches.
struct SidebarView: View {
    @Environment(CatalogStore.self) private var store
    @Binding var selection: String?
    @Binding var isSearching: Bool
    /// Called when a match of the search is opened.
    let opened: () -> Void
    /// Called when a category's list is to be shown: on an iPhone, the next screen.
    let showList: () -> Void
    @Environment(\.showsOneColumn) private var showsOneColumn
    @State private var isShowingSourcebooks = false
    @State private var isShowingAbout = false

    var body: some View {
        @Bindable var store = store
        content
        .searchable(text: $store.globalQuery.text, isPresented: $isSearching, placement: .sidebar,
                    prompt: "Search Everything")
        .navigationTitle("Field Guide")
        .toolbar {
            Button("Sourcebooks", systemImage: "books.vertical") { isShowingSourcebooks = true }
            // The Mac has About in the app menu.
            #if os(iOS)
            // The Mac has Style in the View menu; here it is in the ⋯ menu, with About.
            Menu("More", systemImage: "ellipsis.circle") {
                SkinStylePicker(AppSkins.style, isOffered: AppSkins.offersStyle(in: store.data))
                Button("About", systemImage: "info.circle") { isShowingAbout = true }
            }
            #endif
        }
        .focusedSceneValue(\.isShowingSourcebooks, $isShowingSourcebooks)
        .sheet(isPresented: $isShowingSourcebooks) { SourcebooksView() }
        .sheet(isPresented: $isShowingAbout) { AboutSheet(info: .fieldGuide) }
    }

    private var isShowingMatches: Bool { !store.globalQuery.text.isEmpty }

    #if os(macOS)
    /// One list whose rows change: the Mac keeps the search field inside the sidebar's list, so showing another
    /// list for the matches would replace the field being typed in, and it would lose the focus.
    private var content: some View {
        @Bindable var store = store
        // A match is a button, not a category to select, so clicking one highlights nothing.
        return List(selection: isShowingMatches ? .constant(nil) : $store.category) {
            if isShowingMatches {
                GlobalSearchRows(selection: $selection, opened: opened, showedAll: showList)
            } else {
                categoryRows
            }
        }
        .noMatchesOverlay(isSearching: isShowingMatches)
        // Not a section header: on the Mac a sidebar's header makes room for its Hide button while the pointer is
        // over it, which resized the picker's segments.
        .safeAreaInset(edge: .top) {
            if !isShowingMatches {
                systemPicker
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
            }
        }
    }
    #else
    @ViewBuilder
    private var content: some View {
        if isShowingMatches {
            GlobalSearchResults(selection: $selection, opened: opened, showedAll: showList)
        } else {
            categories
        }
    }

    private var categories: some View {
        @Bindable var store = store
        // On an iPhone a selected row would open its list by itself, also when switching systems chooses a
        // category, so the rows are buttons there.
        return List(selection: showsOneColumn ? nil : $store.category) {
            Section { categoryRows } header: { systemPicker.padding(.bottom, 8) }
        }
        .skinScreen()
    }
    #endif

    private var categoryRows: some View {
        ForEach(store.categories) { category in
            if showsOneColumn {
                Button { open(category) } label: { CategoryButtonLabel(category: category, system: store.system) }
                    .tint(.primary)
                    .entryRow(.waiting)
            } else {
                Label { Text(category.title) } icon: { CategoryIcon(category: category, system: store.system) }
                    .tag(category)
            }
        }
    }

    private func open(_ category: EntryCategory) {
        store.category = category
        showList()
    }

    private var systemPicker: some View {
        @Bindable var store = store
        return Picker("System", selection: $store.system) {
            ForEach(GameSystem.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

/// A category on an iPhone's categories screen, with the chevron of a row that opens the next screen.
private struct CategoryButtonLabel: View {
    let category: EntryCategory
    let system: GameSystem

    var body: some View {
        HStack {
            Label { Text(category.title) } icon: { CategoryIcon(category: category, system: system) }
            Spacer()
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

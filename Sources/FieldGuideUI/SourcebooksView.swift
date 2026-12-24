import CreatureArt
import FieldGuideKit
import SourcebookLore
import SwiftUI
import TablesideShared
import TablesideSyncUI
import UniformTypeIdentifiers

/// Where art and deity lore come from: the user's own Paizo PDFs, used where Scrollkeeper keeps them or copied
/// in. Lists the sourcebooks whose lore Field Guide reads, and the PDFs of art, with the ones that have gone missing.
struct SourcebooksView: View {
    @Environment(ArtModel.self) private var model
    @Environment(SourcebookModel.self) private var sourcebooks
    @Environment(CatalogStore.self) private var store
    @Environment(ScrollkeeperLink.self) private var scrollkeeper
    @Environment(\.dismiss) private var dismiss
    // One file importer serves both buttons: SwiftUI presents only one of several on the same view.
    @State private var isChoosing = false
    @State private var choice = ArtChoice.pdfs
    /// What the user searches the sourcebooks for, by name.
    @State private var searchText = ""
    @AppStorage("sourcebookFilter") private var filter = SourcebookFilter.all

    var body: some View {
        NavigationStack {
            Form {
                // While searching, only the sourcebooks: the matches would be out of sight below the rest.
                if searchedName.isEmpty { introduction }
                sourcebooksSection
                if searchedName.isEmpty { artSections }
            }
            .formStyle(.grouped)
            .navigationTitle("Sourcebooks")
            .searchable(text: $searchText, placement: Self.searchPlacement, prompt: "Search names")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .fileImporter(isPresented: $isChoosing, allowedContentTypes: choice.contentTypes,
                          allowsMultipleSelection: choice == .pdfs) { result in
                if case .success(let urls) = result { chose(urls) }
            }
            .task {
                scrollkeeper.readSharedLibrary()
                scrollkeeper.requestIndex()
                await model.refresh()
                await sourcebooks.refresh(subjects: store.loreSubjects())
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 560)
        #endif
    }

    /// What is typed, without the spaces around it: spaces alone search for nothing.
    private var searchedName: String { searchText.trimmingCharacters(in: .whitespaces) }

    private static var searchPlacement: SearchFieldPlacement {
        #if os(iOS)
        .navigationBarDrawer(displayMode: .always)
        #else
        .automatic
        #endif
    }

    private var introduction: some View {
        Section {
            Text("Deities' and creatures' lore comes from your own Paizo sourcebooks, creature art from your "
                 + "pawn, token and Battle Cards PDFs, and item art from your item decks (Potions & Talismans, "
                 + "Guns, Deck of Endless Treasure, …). Field Guide uses the ones Scrollkeeper downloads where "
                 + "they are, without copying them.")
                .font(.callout).foregroundStyle(.secondary)
            importButtons
            if let progress = sourcebooks.progress ?? model.progress ?? scrollkeeper.requested?.status {
                HStack { ProgressView().controlSize(.small); Text(progress).font(.callout) }
            } else {
                ForEach([sourcebooks.message, model.message].compactMap { $0 }, id: \.self) { message in
                    Text(message).font(.callout)
                }
            }
        }
    }

    @ViewBuilder private var artSections: some View {
        if !model.catalog.missingSources.isEmpty { missingSection }
        if !model.catalog.watchedFolders.isEmpty { foldersSection }
        pdfsSection
        SyncSettingsSection(app: .fieldGuide, sync: model.librarySync,
                            picturesChanged: Bindable(model).picturesChanged)
    }

    /// Beside each other when each fits on one line, otherwise (large text, or an iPhone) under each other, so that no
    /// button breaks inside a word.
    private var importButtons: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                addButtons
                Spacer()
                checkAgainButton
            }
            VStack(alignment: .leading, spacing: 12) {
                addButtons
                checkAgainButton
            }
        }
        #if os(iOS)
        // In a list row, iOS's own label style says it needs only its icon's width, so the row would always "fit".
        .labelStyle(.titleAndIcon)
        #endif
        .formRowButtonStyle()
    }

    /// Also while sourcebooks are read, which can take minutes a book: a PDF added then is read after the current one.
    private var addButtons: some View {
        Group {
            Button("Import from Scrollkeeper…", systemImage: "books.vertical", action: importFromScrollkeeper)
            Button("Add PDFs…", systemImage: "doc.badge.plus") { choose(.pdfs) }
        }
        .disabled(model.progress != nil)
    }

    private var checkAgainButton: some View {
        Button("Check Again", systemImage: "arrow.clockwise") {
            Task {
                await model.refresh(addingNew: true)
                await sourcebooks.refresh(addingNew: true, subjects: store.loreSubjects())
            }
        }
        .disabled(model.progress != nil || sourcebooks.progress != nil)
    }

    /// Scrollkeeper's downloads are used straight away when they're there (the shared App Group folder first);
    /// otherwise the user picks the folder.
    private func importFromScrollkeeper() {
        if let folder = ScrollkeeperDownloads.standard.folder {
            importFolder(folder)
            return
        }
        choose(.folder)
    }

    private func choose(_ choice: ArtChoice) {
        self.choice = choice
        isChoosing = true
    }

    private func chose(_ urls: [URL]) {
        switch choice {
        case .folder:
            guard let folder = urls.first else { return }
            importFolder(folder)
        case .pdfs:
            Task {
                await model.addFiles(urls)
                await sourcebooks.addFiles(urls, subjects: store.loreSubjects())
            }
        }
    }

    private func importFolder(_ folder: URL) {
        Task {
            await model.importFolder(folder)
            await sourcebooks.importFolder(folder, subjects: store.loreSubjects())
        }
    }

    private var sourcebooksSection: some View {
        Section {
            let shown = filter.effective(owned: scrollkeeper.owned)
            let rows = shown.rows(sourcebooks.rows, owned: scrollkeeper.owned)
                .filter { $0.isFound(by: searchedName) }
            if rows.isEmpty {
                Text(shown.emptyMessage(searching: searchedName)).foregroundStyle(.secondary)
            }
            ForEach(rows) { row in
                SourcebookRowView(row: row, process: importFromScrollkeeper)
            }
        } header: {
            HStack {
                Text("Sourcebooks")
                Spacer()
                // Segmented when it fits beside the heading; a menu on narrow screens (the iPhone).
                ViewThatFits {
                    filterPicker.pickerStyle(.segmented).fixedSize()
                    filterPicker.pickerStyle(.menu).fixedSize()
                }
                .labelsHidden()
                .textCase(nil)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if let sync = sourcebooks.syncStatus.text { Text(sync) }
                Text("Each deity's lore comes from one book for its edicts, anathema and other lines, and one for its "
                     + "write-up. The free Divine Mysteries Web Supplement gives nearly every deity's lines. A "
                     + "creature from a Bestiary takes its lore from Monster Core or Monster Core 2 when you have "
                     + "them.")
            }
        }
    }

    /// Shows the filter in effect; choosing one remembers it.
    private var filterPicker: some View {
        let selection = Binding(get: { filter.effective(owned: scrollkeeper.owned) }, set: { filter = $0 })
        return Picker("Show", selection: selection) {
            ForEach(SourcebookFilter.choices(owned: scrollkeeper.owned)) { Text($0.title).tag($0) }
        }
    }

    private var missingSection: some View {
        Section {
            ForEach(model.catalog.missingSources) { source in
                SourceRow(source: source)
            }
        } header: {
            Label("Missing PDFs", systemImage: "exclamationmark.triangle")
        } footer: {
            Text("Field Guide can't reach these PDFs, so their art can't be shown. If they're still there, choose "
                 + "Import from Scrollkeeper… and pick their folder again. If they were deleted or moved, download "
                 + "them again in Scrollkeeper and choose Check Again, or remove them.")
        }
    }

    private var foldersSection: some View {
        Section("Watched folders") {
            ForEach(model.catalog.watchedFolders, id: \.self) { folder in
                HStack {
                    let name = FolderName(path: folder)
                    VStack(alignment: .leading, spacing: 2) {
                        Label(name.title, systemImage: "folder")
                        Text(name.location).font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    Button("Stop Watching") { Task { await model.stopWatching(folder) } }
                        .formRowButtonStyle()
                }
            }
        }
    }

    private var pdfsSection: some View {
        Section("PDFs of Art") {
            if model.catalog.sources.isEmpty {
                Text("No PDFs yet.").foregroundStyle(.secondary)
            }
            ForEach(model.catalog.sources.filter { !$0.isMissing }) { source in
                SourceRow(source: source)
            }
        }
    }
}

/// What the file importer is choosing: Scrollkeeper's folder, or PDFs to keep copies of.
private enum ArtChoice {
    case folder, pdfs

    var contentTypes: [UTType] { self == .folder ? [.folder] : [.pdf] }
}

/// A PDF of creature art, with how much art it gives, and a way to remove it.
private struct SourceRow: View {
    let source: ArtSourceSummary
    @Environment(ArtModel.self) private var model

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(source.title)
                Text(FolderName.place(ofFile: source.place)).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            Text("\(source.artCount) art").font(.caption).foregroundStyle(.secondary)
            Button("Remove", systemImage: "trash", role: .destructive) {
                Task { await model.removeSource(id: source.id) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
        }
    }
}

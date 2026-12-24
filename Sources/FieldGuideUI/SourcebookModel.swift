import FieldGuideKit
import Foundation
import LoreSync
import Observation
import SourcebookLore

/// Deity, creature, ancestry and class lore and places from the user's own sourcebooks (`LoreStore`), and the books
/// they can come from.
@MainActor
@Observable
public final class SourcebookModel {
    /// The books Field Guide reads, and which deities' lore each supplies.
    public let list: SourcebookList
    /// The books read, by title.
    public private(set) var books: [String: BookLore] = [:]
    /// What the books read say about places, by title.
    @ObservationIgnored private var places: [String: BookPlaces] = [:]
    /// The places the books describe, as entries.
    private(set) var world = WorldEntries()
    /// What reading books is doing, while it runs.
    public private(set) var progress: String?
    /// Whether new books, and those an older reader read, have been looked for since the app started.
    private var hasLookedForBooks = false
    /// The result of the last import, shown until dismissed.
    public var message: String?
    /// Whether lore syncs with the user's other devices.
    public private(set) var syncStatus = LoreSyncStatus.unsupported
    @ObservationIgnored private let store: LoreStore?
    /// The store's folder, which syncing keeps its state in.
    @ObservationIgnored private let folder: URL?
    @ObservationIgnored private var sync: LoreSync?
    /// What the catalog asks the books for, kept to show lore that arrives from another device.
    @ObservationIgnored private var subjects = LoreSubjects()
    /// How often the store's lore has been shown (`show`).
    @ObservationIgnored private var showings = 0
    /// How many readings of books are running.
    @ObservationIgnored private var readings = 0
    /// Whether the store tells which book it reads.
    @ObservationIgnored private var isFollowingStore = false
    // Observed, so a page that is open when its lore arrives or is read again shows it.
    private var lore: [String: DeityLore] = [:]
    private var creatureLore: [String: CreatureLore] = [:]
    private var detailsLore: [String: DetailsLore] = [:]
    /// Each ancestry and class, with the book it is credited to, by entry ID, to name both when the book hasn't been
    /// read.
    private var detailsEntries: [String: EntryReference] = [:]
    /// How many creatures, ancestries and classes Foundry credits to each book, for the Sourcebooks screen.
    @ObservationIgnored private var counts: [String: SourcebookRow.Counts] = [:]

    public init(store: LoreStore?, list: SourcebookList = .bundled, folder: URL? = nil) {
        self.store = store
        self.list = list
        self.folder = folder
    }

    /// The model over the store in `Application Support/Field Guide/Sourcebooks`, or a UI test's (`LaunchSourcebook`).
    public static func standard() -> SourcebookModel {
        #if DEBUG
        if let book = LaunchSourcebook() { return book.model() }
        #endif
        let folder = URL.applicationSupportDirectory.appendingPathComponent("Field Guide/Sourcebooks")
        return SourcebookModel(store: try? LoreStore(folder: folder), folder: folder)
    }

    /// Syncs the books' lore with the user's other devices when this build may use iCloud (its Info.plist names the
    /// container, `containerIdentifier`) and iCloud is on.
    public func startSync(containerIdentifier: String = LoreSyncStatus.bundleContainer) async {
        guard sync == nil, let store, let folder, !containerIdentifier.isEmpty else { return }
        let onChange: @Sendable ([String]) async -> Void = { [weak self] _ in await self?.showSyncedLore() }
        sync = await LoreSync.start(containerIdentifier: containerIdentifier, store: store, folder: folder,
                                    onChange: onChange)
        syncStatus = sync == nil ? .off : .on
    }

    /// The deity's lore from the user's books; nil when none of its books has been read.
    public func lore(of entryID: String) -> DeityLore? {
        lore[entryID]
    }

    /// The creature's lore from the user's books; nil when none of its books has been read.
    public func creatureLore(of entryID: String) -> CreatureLore? {
        creatureLore[entryID]
    }

    /// An ancestry's or class's lore for its Details tab: from the user's book, else a note naming the book to add;
    /// nil for other entries.
    public func detailsHTML(of entryID: String) -> String? {
        if let lore = detailsLore[entryID] { return lore.html }
        return detailsEntries[entryID].map { entry in
            "<p class=\"note\"><em>Add your copy of \(entry.credited) in Sourcebooks to read the lore for "
                + "\(entry.name).</em></p>"
        }
    }

    /// Shows the stored lore, starts syncing, then reads new and changed books, and those an older reader read. That
    /// can take minutes a book, so it comes last: the lore is there meanwhile, and each book read is queued for upload.
    public func launch(subjects: LoreSubjects,
                       containerIdentifier: String = LoreSyncStatus.bundleContainer) async {
        await show(subjects)
        await startSync(containerIdentifier: containerIdentifier)
        await readNewBooks(subjects: subjects, showingAlways: false)
    }

    /// Shows what the store holds; with `addingNew`, first reads the books that have appeared or changed.
    public func refresh(addingNew: Bool = false, subjects: LoreSubjects) async {
        if addingNew {
            await readNewBooks(subjects: subjects, showingAlways: true)
        } else {
            await show(subjects)
        }
    }

    private func readNewBooks(subjects: LoreSubjects, showingAlways: Bool) async {
        guard let store else { return }
        let isReadingAgain = books.values.contains { $0.location != nil && $0.readerVersion < BookReader.version }
            || places.values.contains { $0.location != nil && $0.readerVersion < PlaceReader.version }
        await reading(isReadingAgain ? "Reading your sourcebooks again…" : "Looking for new sourcebooks…") {
            let result = await Self.attempt { try await store.addNewFiles(subjects: subjects) }
            report(result, quietWhenNone: true)
            // Also after a failure: books may have been read before it.
            if showingAlways || (try? result.get().isEmpty) != true { await show(subjects) }
            // Last, since until the books are shown, those just read again look as if an older reader read them.
            hasLookedForBooks = true
        }
    }

    /// Watches Scrollkeeper's download folder and reads the sourcebooks in it.
    public func importFolder(_ folder: URL, subjects: LoreSubjects) async {
        guard let store else { return }
        await reading("Processing sourcebooks…") {
            report(await Self.attempt { try await store.importFolder(folder, subjects: subjects) },
                   quietWhenNone: false)
            await show(subjects)
        }
    }

    /// Reads the sourcebooks among PDFs the user chose.
    public func addFiles(_ files: [URL], subjects: LoreSubjects) async {
        guard let store else { return }
        await reading(Self.readingMessage(for: files, list: list)) {
            report(await Self.attempt { try await store.addFiles(files, subjects: subjects) }, quietWhenNone: false)
            await show(subjects)
        }
    }

    /// Runs `body`, which reads books, with `message` as the progress until the first book is read. The user can add a
    /// PDF, and Scrollkeeper hand one over, while others are read, so the progress ends with the last reading.
    private func reading(_ message: String, _ body: () async -> Void) async {
        readings += 1
        progress = message
        await followStore()
        await body()
        readings -= 1
        if readings == 0 { progress = nil }
    }

    /// Names each book in the progress when its reading starts.
    private func followStore() async {
        guard !isFollowingStore, let store else { return }
        isFollowingStore = true
        await store.reportReading { [weak self] reading in
            Task { @MainActor in self?.show(reading) }
        }
    }

    private func show(_ reading: LoreStore.Reading) {
        // The last book may have been read before its turn on the main actor came.
        guard readings > 0 else { return }
        progress = Self.message(for: reading)
    }

    /// "Processing Pathfinder Monster Core, 3 more to go…".
    static func message(for reading: LoreStore.Reading) -> String {
        reading.waiting == 0 ? "Processing \(reading.title)…"
            : "Processing \(reading.title), \(reading.waiting) more to go…"
    }

    /// Shows what the store holds. A later call wins over one that is still waiting for the store.
    private func show(_ subjects: LoreSubjects) async {
        guard let store else { return }
        self.subjects = subjects
        showings += 1
        let showing = showings
        let snapshot = await store.snapshot(for: subjects)
        guard showing == showings else { return }
        books = snapshot.books
        if places != snapshot.places {
            places = snapshot.places
            world = WorldEntries(WorldPlaces.bundled.pages(from: places))
        }
        lore = snapshot.deities
        creatureLore = snapshot.creatures
        detailsLore = snapshot.details
        detailsEntries = Dictionary(subjects.details.map { ($0.id, $0) }) { first, _ in first }
        counts = SourcebookRow.Counts.of(subjects)
    }

    /// The state of each book in the list, for the Sourcebooks screen. The sample sourcebooks are only for trying
    /// Field Guide, so they drop out once the user has processed a book of their own; their lore still stands in.
    public var rows: [SourcebookRow] {
        var counts = self.counts
        for sources in list.deities.values {
            sources.books.forEach { counts[$0, default: .init()].deities += 1 }
        }
        let hasOwnBook = Set(books.keys).union(places.keys).contains { !SourcebookList.isSample($0) }
        return list.books.filter { !hasOwnBook || !SourcebookList.isSample($0.title) }.map { book in
            SourcebookRow(book: book, counts: counts[book.title] ?? .init(), read: books[book.title],
                          places: places[book.title], wasLookedFor: hasLookedForBooks)
        }
    }

    /// "Processing Pathfinder Monster Core…" for one book, else "Processing sourcebooks…".
    static func readingMessage(for files: [URL], list: SourcebookList) -> String {
        guard files.count == 1, let file = files.first else { return "Processing sourcebooks…" }
        let title = SourcebookIdentifier(list: list).book(namedBy: file)?.title
            ?? file.deletingPathExtension().lastPathComponent
        return "Processing \(title)…"
    }

    /// Shows lore that arrived from another device.
    private func showSyncedLore() async {
        await show(subjects)
    }

    /// Reports what reading did.
    private func report(_ result: Result<[String], Error>, quietWhenNone: Bool) {
        switch result {
        case .success(let titles) where titles.isEmpty:
            if !quietWhenNone { message = "No new sourcebooks found." }
        case .success(let titles):
            message = titles.count == 1 ? "Processed \(titles[0])." : "Processed \(titles.count) sourcebooks."
        case .failure(let error):
            message = "Processing sourcebooks failed: \(error.localizedDescription)"
        }
    }

    private static func attempt(_ body: () async throws -> [String]) async -> Result<[String], Error> {
        do {
            return .success(try await body())
        } catch {
            return .failure(error)
        }
    }
}

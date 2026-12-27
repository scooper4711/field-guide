import ArtExtraction
import Foundation
import PDFKit

/// The deity and creature lore read from the user's sourcebooks, kept in `lore.json` in the store's folder, with the
/// folders whose new PDFs are read (Scrollkeeper's downloads).
public actor LoreStore {
    struct Stored: Codable {
        var books: [String: BookLore] = [:]
        var watchedFolders: [FileReference] = []
    }

    private let file: URL
    private let list: SourcebookList
    private var stored: Stored
    private var onRead: @Sendable (String) -> Void = { _ in }
    private var onReading: @Sendable (Reading) -> Void = { _ in }
    /// The titles of the books that are to be read after the one being read, as far as their names tell.
    private var waiting: Set<String> = []
    /// The books read but not saved yet.
    private var unsaved: [String] = []

    public init(folder: URL, list: SourcebookList = .bundled) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appendingPathComponent("lore.json")
        self.list = list
        stored = (try? JSONDecoder().decode(Stored.self, from: Data(contentsOf: file))) ?? Stored()
    }

    /// The books read, by title.
    public var books: [String: BookLore] { stored.books }

    /// Calls `onRead` with the title of each book read here from now on, once its lore is saved.
    public func reportBooksRead(to onRead: @escaping @Sendable (String) -> Void) {
        self.onRead = onRead
    }

    /// A book being read, and how many wait after it.
    public struct Reading: Equatable, Sendable {
        public var title: String
        public var waiting: Int

        public init(title: String, waiting: Int) {
            self.title = title
            self.waiting = waiting
        }
    }

    /// Calls `onReading` with each book from now on when its reading starts.
    public func reportReading(to onReading: @escaping @Sendable (Reading) -> Void) {
        self.onReading = onReading
    }

    public var watchedFolders: [String] { stored.watchedFolders.map(\.path) }

    /// What the store gives each of the entries, all from the same moment.
    public struct Snapshot: Sendable {
        public var books: [String: BookLore] = [:]
        public var deities: [String: SourcedLore<DeityLore>] = [:]
        public var creatures: [String: SourcedLore<CreatureLore>] = [:]
        public var details: [String: SourcedLore<DetailsLore>] = [:]
    }

    /// The books and the lore of `subjects`, and of every deity in the list, in one call: while books are read, each
    /// call waits for the book being read.
    public func snapshot(for subjects: LoreSubjects) -> Snapshot {
        var snapshot = Snapshot(books: stored.books)
        for id in Set(list.deities.keys).union(subjects.deityNames.keys) { snapshot.deities[id] = lore(of: id) }
        for creature in subjects.creatures { snapshot.creatures[creature.id] = lore(of: creature) }
        for entry in subjects.details { snapshot.details[entry.id] = details(of: entry) }
        return snapshot
    }

    /// What the user's books give the deity: its stat lines from one book and its prose from another, as
    /// `sourcebooks.json` assigns them; nil when none of its books has been read. Its books are those whose lore shows,
    /// but not one that only its intercession's note names.
    public func lore(of entryID: String) -> SourcedLore<DeityLore>? {
        guard let sources = list.deities[entryID] else { return sampleLore(of: entryID) }
        let stats = sources.stats.flatMap { stored.books[$0]?.deities[entryID]?.statLines } ?? []
        let prose = sources.prose.flatMap { stored.books[$0]?.deities[entryID]?.paragraphs } ?? []
        let intercession = sources.intercession.flatMap { stored.books[$0]?.deities[entryID]?.intercession }
        let lore = DeityLore(statLines: stats, paragraphs: prose, intercession: intercession,
                             intercessionNote: intercession == nil ? nil : legacyNote(for: sources.intercession))
        if lore.isEmpty { return sampleLore(of: entryID) }
        let books = [lore.shownLines.isEmpty ? nil : sources.stats, prose.isEmpty ? nil : sources.prose,
                     intercession == nil || lore.intercessionNote != nil ? nil : sources.intercession]
        return SourcedLore(lore, from: books.compactMap(\.self))
    }

    /// The deity's lore from its game's sample sourcebook, which stands in for books the user hasn't read.
    private func sampleLore(of entryID: String) -> SourcedLore<DeityLore>? {
        guard let title = SourcebookList.sample(forEntry: entryID)?.title,
              let lore = stored.books[title]?.deities[entryID] else { return nil }
        return SourcedLore(lore, from: [title])
    }

    /// What the user's books give the creature: for an adventure's creature whose lore is a bestiary creature's
    /// (`SourcebookList.creatures`), that creature's; else from the first of its books
    /// (`SourcebookList.creatureBooks(for:)`, then its game's sample) that has been read and prints it, so Monster
    /// Core's lore is used over a Bestiary's whichever was read first; nil when none has.
    public func lore(of creature: EntryReference) -> SourcedLore<CreatureLore>? {
        if let source = list.creatures[creature.id],
           let lore = printedLore(of: EntryReference(id: creature.id, name: source.name, credited: source.book)) {
            return lore
        }
        return printedLore(of: creature)
    }

    /// What the user's books give the ancestry or class for its Details: from the book Foundry credits, else the
    /// sample of its game; nil when neither has been read.
    public func details(of entry: EntryReference) -> SourcedLore<DetailsLore>? {
        let key = TextRepair.matchKey(entry.name)
        return ([list.title(of: entry.credited)] + Self.sampleTitles(for: entry.id)).lazy
            .compactMap { title in self.stored.books[title]?.details[key].map { SourcedLore($0, from: [title]) } }
            .first
    }

    /// The sample sourcebook of the entry's game, which comes after every real book.
    private static func sampleTitles(for entryID: String) -> [String] {
        SourcebookList.sample(forEntry: entryID).map { [$0.title] } ?? []
    }

    private func printedLore(of creature: EntryReference) -> SourcedLore<CreatureLore>? {
        let keys = CreatureLore.keys(for: creature.name)
        for title in list.creatureBookTitles(for: creature.credited) + Self.sampleTitles(for: creature.id) {
            guard let creatures = stored.books[title]?.creatures else { continue }
            if let lore = keys.lazy.compactMap({ creatures[$0] }).first { return SourcedLore(lore, from: [title]) }
        }
        return nil
    }

    /// The note an intercession from a book written for the rules before the remaster carries.
    private func legacyNote(for title: String?) -> String? {
        guard let book = list.books.first(where: { $0.title == title }), book.isLegacy == true else { return nil }
        return "Intercession from \(book.title), written for the rules before the remaster."
    }

    /// Reads the sourcebooks among `files`, which the user chose; returns the titles read. Like every reading of
    /// books, it goes to the store once a book and then gives its thread back (`Task.yield`), so syncing and the pages
    /// get their turn in between, also when every other thread is busy.
    public nonisolated func addFiles(_ files: [URL], subjects: LoreSubjects) async throws -> [String] {
        var read: [String] = []
        let identifier = SourcebookIdentifier(list: list)
        await wait(for: files.compactMap { identifier.book(namedBy: $0)?.title })
        for file in files {
            if let title = await readChosen(file, subjects: subjects) { read.append(title) }
            await Task.yield()
        }
        try await save()
        return read
    }

    /// Watches `folder` and reads the sourcebooks in it; returns the titles read.
    public nonisolated func importFolder(_ folder: URL, subjects: LoreSubjects) async throws -> [String] {
        let reference = try await watch(folder)
        let read = await read(await files(in: reference), subjects: subjects)
        try await save()
        return read
    }

    /// Reads the sourcebooks that have appeared in the watched folders, or changed, and those an older reader read,
    /// in a watched folder or chosen by the user.
    public nonisolated func addNewFiles(subjects: LoreSubjects) async throws -> [String] {
        var titles: [String] = []
        for folder in await stored.watchedFolders {
            titles += await read(await files(in: folder), subjects: subjects)
        }
        titles += await read(await outdatedBooks(), subjects: subjects)
        try await save()
        return titles
    }

    public func unwatch(_ path: String) throws {
        stored.watchedFolders.removeAll { $0.path == path }
        try save()
    }

    private func watch(_ folder: URL) throws -> FileReference {
        let reference = try FileReference(folder)
        if !stored.watchedFolders.contains(where: { $0.path == reference.path }) {
            stored.watchedFolders.append(reference)
        }
        return reference
    }

    /// A PDF to read: `file`, in the folder `access` opens, or else the PDF `access` leads to.
    private struct BookFile {
        var access: FileReference
        var file: URL?
        var title: String?
    }

    private func files(in folder: FileReference) -> [BookFile] {
        let files = folder.withAccess { Self.sourcebookFiles(in: $0, list: list) } ?? []
        let identifier = SourcebookIdentifier(list: list)
        return files.map { BookFile(access: folder, file: $0, title: identifier.book(namedBy: $0)?.title) }
    }

    /// The books an older reader read from a PDF on this device. The watched folders are read first, so these are the
    /// PDFs the user chose one by one.
    private func outdatedBooks() -> [BookFile] {
        stored.books.values.filter { $0.readerVersion < BookReader.version }.sorted { $0.title < $1.title }
            .compactMap { book in book.location.map { BookFile(access: $0, title: book.title) } }
    }

    private nonisolated func read(_ files: [BookFile], subjects: LoreSubjects) async -> [String] {
        var titles: [String] = []
        await wait(for: files.compactMap(\.title))
        for file in files {
            if let title = await read(file, subjects: subjects) { titles.append(title) }
            await Task.yield()
        }
        return titles
    }

    /// Counts the books that aren't stored, or that an older reader read, as waiting. Whether a stored book's PDF has
    /// changed shows only when its turn comes.
    private func wait(for titles: [String]) {
        waiting.formUnion(titles.filter { (stored.books[$0]?.readerVersion ?? 0) < BookReader.version })
    }

    private func read(_ book: BookFile, subjects: LoreSubjects) -> String? {
        // Here, since the PDF may be out of reach.
        if let title = book.title { waiting.remove(title) }
        return book.access.withAccess { url in
            readIfNew(book.file ?? url, subjects: subjects, openingToIdentify: book.file == nil)
        } ?? nil
    }

    private func readChosen(_ file: URL, subjects: LoreSubjects) -> String? {
        withAccess(to: file) { readIfNew(file, subjects: subjects, openingToIdentify: true) }
    }

    /// The PDFs in `folder` that are sourcebooks, by their names: for each book the largest, its single-file edition
    /// rather than one of the chapters of a file-per-chapter download, which name the book too.
    public static func sourcebookFiles(in folder: URL, list: SourcebookList) -> [URL] {
        let identifier = SourcebookIdentifier(list: list)
        let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey])
        let pdfs = (enumerator?.compactMap { $0 as? URL } ?? []).filter { $0.pathExtension.lowercased() == "pdf" }
        let named = pdfs.compactMap { file in identifier.book(namedBy: file).map { ($0.title, file) } }
        let byBook = Dictionary(grouping: named, by: \.0)
        return byBook.values.compactMap { files in files.map(\.1).max { size(of: $0) < size(of: $1) } }
            .sorted { $0.path < $1.path }
    }

    private static func size(of file: URL) -> Int {
        (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    }

    /// Reads the PDF when it is a sourcebook whose lore isn't stored yet from this file and reader; returns its title.
    private func readIfNew(_ file: URL, subjects: LoreSubjects, openingToIdentify: Bool) -> String? {
        let identifier = SourcebookIdentifier(list: list)
        let named = identifier.book(namedBy: file)
        if let named { waiting.remove(named.title) }
        guard named != nil || openingToIdentify, let document = PDFDocument(url: file),
              let book = named ?? identifier.book(of: file, document: document) else { return nil }
        if let existing = stored.books[book.title] {
            // A newer app's reading, from another device, is better than this app's.
            if existing.readerVersion > BookReader.version { return nil }
            // Another device's newer edition would win over this one again, at every sync. One read here gives way.
            if existing.location == nil,
               BookReader.date(of: document) ?? .distantPast < existing.sourceDate ?? .distantPast { return nil }
            if existing.readerVersion == BookReader.version, let digest = try? BookReader.digest(of: file),
               digest == existing.sourceDigest { return nil }
        }
        onReading(Reading(title: book.title, waiting: waiting.count))
        guard let lore = try? BookReader(list: list, subjects: subjects).read(book, from: document, file: file)
        else { return nil }
        stored.books[book.title] = lore
        unsaved.append(book.title)
        // Reading many books takes minutes: the app may be closed before the last. The caller saves again at the end,
        // and reports a failure.
        try? save()
        return book.title
    }

    private func withAccess<Result>(to file: URL, _ body: () -> Result) -> Result {
        let accessing = file.startAccessingSecurityScopedResource()
        defer { if accessing { file.stopAccessingSecurityScopedResource() } }
        return body()
    }

    /// Keeps `record`, from another device, when it is better than the stored one; returns its title when kept.
    func adopt(_ record: BookLore) -> String? {
        let existing = stored.books[record.title]
        if let existing, !record.isPreferred(over: existing) { return nil }
        var adopted = record
        adopted.location = existing?.sourceDigest == record.sourceDigest ? existing?.location : nil
        stored.books[record.title] = adopted
        return record.title
    }

    func save() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try encoder.encode(stored).write(to: file, options: .atomic)
        unsaved.forEach(onRead)
        unsaved = []
    }
}

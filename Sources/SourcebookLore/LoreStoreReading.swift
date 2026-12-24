import ArtExtraction
import Foundation
import PDFKit

/// Reading the user's PDFs into the store.
extension LoreStore {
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
        let lore = stored.books.values.filter { $0.readerVersion < BookReader.version }.map { ($0.title, $0.location) }
        let places = places.values.filter { $0.readerVersion < PlaceReader.version }.map { ($0.title, $0.location) }
        let locations = Dictionary(lore + places) { $0 ?? $1 }
        return locations.sorted { $0.key < $1.key }
            .compactMap { title, location in location.map { BookFile(access: $0, title: title) } }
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
        waiting.formUnion(titles.filter { title in
            guard let book = list.books.first(where: { $0.title == title }) else { return false }
            let needsLore = book.givesLore && (stored.books[title]?.readerVersion ?? 0) < BookReader.version
            let needsPlaces = worldPlaces.reader(for: book) != nil
                && (places[title]?.readerVersion ?? 0) < PlaceReader.version
            return needsLore || needsPlaces
        })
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
        let placeReader = worldPlaces.reader(for: book)
        let edition = BookReader.date(of: document)
        let needsLore = book.givesLore
            && needsReading(stored.books[book.title], version: BookReader.version, edition: edition, file: file)
        let needsPlaces = placeReader != nil
            && needsReading(places[book.title], version: PlaceReader.version, edition: edition, file: file)
        guard needsLore || needsPlaces else { return nil }
        onReading(Reading(title: book.title, waiting: waiting.count))
        do {
            // Both before either is kept, so a PDF that can't be read changes nothing.
            let lore = try needsLore
                ? BookReader(list: list, subjects: subjects).read(book, from: document, file: file) : nil
            let read = try needsPlaces ? placeReader?.read(book, from: document, file: file) : nil
            if let lore { stored.books[book.title] = lore }
            if let read { places[book.title] = read }
        } catch {
            return nil
        }
        unsaved.append(book.title)
        // Reading many books takes minutes: the app may be closed before the last. The caller saves again at the end,
        // and reports a failure.
        try? save()
        return book.title
    }

    /// Whether `file`, of that edition, is to be read although `existing` was read from the book. The reader's version
    /// now is `version`.
    private func needsReading(_ existing: (some BookRecord)?, version: Int, edition: Date?, file: URL) -> Bool {
        guard let existing else { return true }
        // A newer app's reading, from another device, is better than this app's.
        if existing.readerVersion > version { return false }
        // Another device's newer edition would win over this one again, at every sync. One read here gives way.
        if existing.location == nil,
           edition ?? .distantPast < existing.sourceDate ?? .distantPast { return false }
        guard existing.readerVersion == version, let digest = try? BookReader.digest(of: file) else { return true }
        return digest != existing.sourceDigest
    }

    private func withAccess<Result>(to file: URL, _ body: () -> Result) -> Result {
        let accessing = file.startAccessingSecurityScopedResource()
        defer { if accessing { file.stopAccessingSecurityScopedResource() } }
        return body()
    }
}

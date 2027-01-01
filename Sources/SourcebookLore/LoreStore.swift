import ArtExtraction
import Foundation

/// The deity and creature lore read from the user's sourcebooks, kept in `lore.json` in the store's folder, with the
/// folders whose new PDFs are read (Scrollkeeper's downloads), and what the books say about places, in `places.json`.
public actor LoreStore {
    struct Stored: Codable {
        var books: [String: BookLore] = [:]
        var watchedFolders: [FileReference] = []
    }

    private let file: LoreFile<Stored>
    private let placeFile: LoreFile<[String: BookPlaces]>
    let list: SourcebookList
    let worldPlaces: WorldPlaces
    var stored: Stored
    /// What the books say about places, by the book's title.
    public internal(set) var places: [String: BookPlaces] {
        didSet { placesAreSaved = false }
    }
    private var placesAreSaved = true
    private var onRead: @Sendable (String) -> Void = { _ in }
    private(set) var onReading: @Sendable (Reading) -> Void = { _ in }
    /// The titles of the books that are to be read after the one being read, as far as their names tell.
    var waiting: Set<String> = []
    /// The books read but not saved yet.
    var unsaved: [String] = []

    public init(folder: URL, list: SourcebookList = .bundled, worldPlaces: WorldPlaces = .bundled) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = LoreFile(url: folder.appendingPathComponent("lore.json"))
        placeFile = LoreFile(url: folder.appendingPathComponent("places.json"))
        self.list = list
        self.worldPlaces = worldPlaces
        stored = try file.load() ?? Stored()
        places = try placeFile.load() ?? [:]
    }

    /// The books read, by title.
    public var books: [String: BookLore] { stored.books }

    /// The books' lore and places in one call: while books are read, each call waits for the book being read.
    public var records: (books: [BookLore], places: [BookPlaces]) {
        (Array(stored.books.values), Array(places.values))
    }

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

    func save() throws {
        try file.save(stored)
        if !placesAreSaved {
            try placeFile.save(places)
            placesAreSaved = true
        }
        unsaved.forEach(onRead)
        unsaved = []
    }
}

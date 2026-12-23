import FieldGuideKit
import SourcebookLore

/// A sourcebook on the Sourcebooks screen: what it supplies, and whether Field Guide has read it.
public struct SourcebookRow: Identifiable, Equatable {
    /// How many entries' lore a book supplies or may supply.
    public struct Counts: Equatable, Sendable {
        public var deities = 0
        /// The creatures Foundry credits to the book.
        public var creatures = 0
        /// The ancestries and classes Foundry credits to the book.
        public var details = 0

        public init(deities: Int = 0, creatures: Int = 0, details: Int = 0) {
            self.deities = deities
            self.creatures = creatures
            self.details = details
        }

        /// The creatures', ancestries' and classes' counts by the book Foundry credits them to.
        static func of(_ subjects: LoreSubjects) -> [String: Counts] {
            var counts: [String: Counts] = [:]
            subjects.creatures.forEach { counts[$0.credited, default: .init()].creatures += 1 }
            subjects.details.forEach { counts[$0.credited, default: .init()].details += 1 }
            return counts
        }
    }

    public let book: Sourcebook
    public let counts: Counts
    /// The book as read, or nil when Field Guide hasn't read it.
    public let read: BookLore?
    /// Whether the book's PDF has been looked for since the app started.
    public var wasLookedFor = false

    public var id: String { book.id }
    public var isRead: Bool { read != nil }
    /// Whether the book was read on another device: this one has its lore but not its PDF.
    public var isReadElsewhere: Bool { read != nil && read?.location == nil }
    /// Whether an older reader read the book here and it couldn't be read again: its PDF was moved or deleted.
    public var needsItsPDF: Bool {
        guard let read, read.location != nil else { return false }
        return wasLookedFor && read.readerVersion < BookReader.version
    }

    /// Whether the book is one the user searches for by `name`: its title has every word of it, or one of the other
    /// names it goes by does.
    public func isFound(by name: String) -> Bool {
        ([book.title] + book.aliases).contains { EntryQuery.isName($0, foundBy: name) }
    }

    /// What the book supplies, such as "Deity lore: 3 deities · Creature lore: 497 creatures".
    public var supplies: String {
        if SourcebookList.isSample(book.title) { return "Placeholder lore for trying Field Guide" }
        let parts = [Wording(label: "Deity lore", one: "deity", many: "deities").text(counts.deities),
                     Wording(label: "Creature lore", one: "creature", many: "creatures").text(counts.creatures),
                     Wording(label: "Ancestry and class lore", one: "entry", many: "entries").text(counts.details)]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }

    /// How a count of what a book supplies reads.
    private struct Wording {
        let label: String
        let one: String
        let many: String

        /// "Deity lore: 3 deities", or nil for none.
        func text(_ count: Int) -> String? {
            count > 0 ? "\(label): \(count) \(count == 1 ? one : many)" : nil
        }
    }
}

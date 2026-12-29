import Foundation

/// The sample sourcebooks (`SampleSourcebook`), one for each game: placeholder text under real creatures', deities',
/// ancestries' and classes' names, for App Review and anyone without Paizo's books to try reading lore. A sample's
/// lore goes only to its own game's entries, and comes after any real book's. They are the shipped list's `samples`.
extension SourcebookList {
    public static let sampleBooks = bundled.samples.map(\.book)

    private static let sampleTitles = Set(sampleBooks.map(\.title))

    public static func isSample(_ title: String) -> Bool {
        sampleTitles.contains(title)
    }

    /// The sample for `game`, as entry IDs name it, such as "pf2e".
    public static func sample(ofGame game: String) -> Sourcebook? {
        bundled.samples.first { $0.game == game }?.book
    }

    /// The sample for the game of the entry `id` names; nil for an ID that names no game a sample covers.
    public static func sample(forEntry id: String) -> Sourcebook? {
        game(ofEntry: id).flatMap(sample(ofGame:))
    }

    /// Whether the sample `title` gives lore to the entry `id`: only to its own game's entries.
    public static func sample(_ title: String, covers id: String) -> Bool {
        sample(forEntry: id)?.title == title
    }

    /// The game an entry ID names, such as "sf2e" for "Compendium.sf2e.deities.Item.d56paSkcwvll2OhR".
    static func game(ofEntry id: String) -> String? {
        let parts = id.split(separator: ".", maxSplits: 2)
        guard parts.count > 2, parts[0] == "Compendium" else { return nil }
        return String(parts[1])
    }
}

import Foundation

extension LoreStore {
    /// Merges records of books read on other devices, keeping this device's location of a PDF it has too; returns the
    /// titles whose lore changed.
    public func merge(_ incoming: [BookLore], places: [BookPlaces] = []) throws -> [String] {
        var changed: [String] = []
        for record in incoming {
            guard let kept = record.replacing(stored.books[record.title]) else { continue }
            stored.books[record.title] = kept
            changed.append(record.title)
        }
        for record in places {
            guard let kept = record.replacing(self.places[record.title]) else { continue }
            self.places[record.title] = kept
            if !changed.contains(record.title) { changed.append(record.title) }
        }
        if !changed.isEmpty { try save() }
        return changed
    }

    /// The records of `titles` to send to other devices; titles not read are left out.
    public func sharedRecords(_ titles: [String]) -> [BookLore] {
        titles.compactMap { books[$0]?.shared }
    }
}

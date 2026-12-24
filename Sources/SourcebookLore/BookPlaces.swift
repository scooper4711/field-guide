import ArtExtraction
import Foundation

/// What a book says about places. It isn't part of `BookLore`: a version of the app that doesn't know places would
/// drop them from that record and sync it without them.
public struct BookPlaces: BookRecord {
    public var title: String
    public var location: FileReference?
    public var sourceDigest: String
    public var sourceDate: Date?
    /// The `PlaceReader.version` that read it.
    public var readerVersion: Int
    public var importedAt: Date
    /// The text by the place's ID.
    public var places: [String: PlaceLore]

    public init(title: String, location: FileReference?, sourceDigest: String, sourceDate: Date?,
                readerVersion: Int, importedAt: Date, places: [String: PlaceLore]) {
        self.title = title
        self.location = location
        self.sourceDigest = sourceDigest
        self.sourceDate = sourceDate
        self.readerVersion = readerVersion
        self.importedAt = importedAt
        self.places = places
    }
}

/// The places each book describes, in the book's order: the names in `world-places.json`, written by hand from the
/// book's bookmarks, and how the book is set.
public struct WorldPlaces: Sendable {
    /// A region of a book, with the names of its places.
    struct Region: Codable {
        var region: String
        var places: [String]
    }

    /// The places by the book's title, each region before its own.
    public let places: [String: [Place]]
    let styles: [String: PlaceStyle]

    public init(places: [String: [Place]], styles: [String: PlaceStyle]) {
        self.places = places
        self.styles = styles
    }

    /// The places shipped with the app; none when the list is missing.
    public static let bundled: WorldPlaces = {
        let url = Bundle.module.url(forResource: "world-places", withExtension: "json")
        let books = url.flatMap { try? JSONDecoder().decode([String: [Region]].self, from: Data(contentsOf: $0)) }
        let places = (books ?? [:]).mapValues { regions in
            regions.flatMap { region in
                [Place(name: region.region)] + region.places.map { Place(name: $0, region: region.region) }
            }
        }
        return WorldPlaces(places: places, styles: PlaceStyle.bundled)
    }()

    /// The reader for the book's places; nil for a book that describes none.
    func reader(for book: Sourcebook) -> PlaceReader? {
        guard book.supplies.contains(.places), let places = places[book.title], let style = styles[book.title]
        else { return nil }
        return PlaceReader(places: places, style: style)
    }
}

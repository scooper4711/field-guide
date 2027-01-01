import CloudKit
import Foundation
import SourcebookLore
import Synchronization
@testable import LoreSync

/// Records what syncing queues for the engine.
final class RecordingQueue: LoreChangeQueue {
    private let queued = Mutex<(zones: Int, records: [CKRecord.ID])>((0, []))

    var zones: Int { queued.withLock { $0.zones } }
    var records: [CKRecord.ID] { queued.withLock { $0.records } }

    func forgetQueued() { queued.withLock { $0 = (0, []) } }
    func saveZone() { queued.withLock { $0.zones += 1 } }
    func saveRecords(_ recordIDs: [CKRecord.ID]) { queued.withLock { $0.records += recordIDs } }
    func removeSaves(_ recordIDs: [CKRecord.ID]) {
        queued.withLock { $0.records.removeAll(where: recordIDs.contains) }
    }
}

/// Collects what happens, in order, from any task. A class, since Xcode 26 doesn't let two tasks share a local `Mutex`.
final class EventLog: Sendable {
    private let events = Mutex<[String]>([])

    var all: [String] { events.withLock { $0 } }
    func add(_ event: String) { events.withLock { $0.append(event) } }
}

/// Collects the titles syncing reports as changed.
actor ChangeLog {
    private(set) var titles: [String] = []
    func add(_ changed: [String]) { titles += changed }
}

/// Lore records and a store in a temporary folder.
enum LoreFixture {
    static let base = Date(timeIntervalSince1970: 1_700_000_000)

    static func lore(title: String = "Test Gods", digest: String = "a", edition: Double = 0,
                     paragraph: String = "Lore.") -> BookLore {
        BookLore(title: title, location: nil, sourceDigest: digest, sourceDate: base.addingTimeInterval(edition),
                 readerVersion: BookReader.version, importedAt: base,
                 deities: ["id.abadar": DeityLore(paragraphs: [paragraph])])
    }

    /// What a book says about a made-up place.
    static func places(title: String = "Test World", digest: String = "w", edition: Double = 0,
                       paragraph: String = "Flat.") -> BookPlaces {
        let section = DetailsSection(heading: "", paragraphs: [.init(paragraph)])
        return BookPlaces(title: title, location: nil, sourceDigest: digest,
                          sourceDate: base.addingTimeInterval(edition), readerVersion: PlaceReader.version,
                          importedAt: base, places: ["world.aland": PlaceLore(page: "3", sections: [section])])
    }

    static func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// A store in `folder` holding `books`.
    static func store(in folder: URL, holding books: [BookLore], places: [BookPlaces] = []) async throws -> LoreStore {
        let store = try LoreStore(folder: folder)
        _ = try await store.merge(books, places: places)
        return store
    }
}

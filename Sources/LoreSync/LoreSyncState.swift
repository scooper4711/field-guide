import CloudKit
import Foundation
import SourcebookLore

/// What syncing remembers between launches: the engine's own state, and the server's last known system fields of
/// each book's record (its change tag), so the next save of a book doesn't conflict with itself.
struct LoreSyncState: Codable {
    var engine: CKSyncEngine.State.Serialization?
    /// Each record's archived system fields, by record name.
    var systemFields: [String: Data] = [:]
    /// Which reading of each book the server holds (`LoreRecordCoder.reading`), by record name. Optional, since
    /// files from before it have none, and losing the rest of the state would start syncing over.
    var readings: [String: String]?
    /// The names of the records a later version of the app wrote in a format this one can't read, which must not be
    /// saved over.
    var laterRecords: Set<String>?
    /// The `LoreRecordCoder.fetchVersion` whose records were all fetched; nil before there was one.
    var fetchedVersion: Int?

    /// The state saved in `file`, or a fresh one.
    static func load(from file: URL) -> LoreSyncState {
        (try? Data(contentsOf: file)).flatMap { try? PropertyListDecoder().decode(Self.self, from: $0) }
            ?? LoreSyncState()
    }

    func save(to file: URL) throws {
        try PropertyListEncoder().encode(self).write(to: file, options: .atomic)
    }

    /// Remembers the server's copy of a record.
    mutating func remember(_ record: CKRecord) {
        let archiver = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: archiver)
        archiver.finishEncoding()
        let name = record.recordID.recordName
        systemFields[name] = archiver.encodedData
        readings = (readings ?? [:]).merging([name: LoreRecordCoder.reading(in: record)]) { $1 }
        laterRecords?.remove(name)
        if LoreRecordCoder.isLater(record) { laterRecords = (laterRecords ?? []).union([name]) }
    }

    /// Forgets the server's copy of a record that is gone.
    mutating func forget(_ recordID: CKRecord.ID) {
        systemFields[recordID.recordName] = nil
        readings?[recordID.recordName] = nil
        laterRecords?.remove(recordID.recordName)
    }

    /// Forgets all the server held, after the account changed or the zone was deleted.
    mutating func forgetAll() {
        systemFields = [:]
        readings = nil
        laterRecords = nil
    }

    /// Whether the server is known to hold the record in a later format than this version of the app reads.
    func isLater(_ recordID: CKRecord.ID) -> Bool {
        laterRecords?.contains(recordID.recordName) ?? false
    }

    /// Whether there is nothing to send for the record: the server is known to hold this reading of the book, or a
    /// later format.
    func isSettled(_ record: some SyncedRecord) -> Bool {
        isLater(record.recordID)
            || readings?[record.recordID.recordName] == LoreRecordCoder.reading(of: record)
    }

    /// The server's last known copy of a record, with its system fields only; nil when none is known.
    func knownRecord(_ recordID: CKRecord.ID) -> CKRecord? {
        guard let data = systemFields[recordID.recordName],
              let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        unarchiver.requiresSecureCoding = true
        defer { unarchiver.finishDecoding() }
        return CKRecord(coder: unarchiver)
    }
}

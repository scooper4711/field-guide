import CloudKit
import CryptoKit
import Foundation
import SourcebookLore

/// A record of a book that syncs: its CloudKit record type, and what its record names start with.
protocol SyncedRecord: BookRecord {
    static var recordType: CKRecord.RecordType { get }
    static var namePrefix: String { get }
}

extension BookLore: SyncedRecord {
    static let recordType = "BookLore"
    static let namePrefix = "book-"
}

extension BookPlaces: SyncedRecord {
    static let recordType = "PlaceLore"
    static let namePrefix = "places-"
}

extension SyncedRecord {
    var recordID: CKRecord.ID { LoreRecordCoder.recordID(of: title, as: Self.self) }
}

/// Turns what was read from a book into a CloudKit record and back: the provenance as plain fields, and the lore or
/// places, as JSON without the device's location of the PDF, as an asset, since a bestiary's lore can pass a record's
/// 1 MB limit.
struct LoreRecordCoder: Sendable {
    /// The layout of a record's fields and of its JSON; a record without one is of format 1. Raised when an app of
    /// this version would lose something of a later record by reading it.
    static let format: Int64 = 1
    /// Raised when this version reads records an earlier one skipped, so each device fetches them once: a new record
    /// type, or a later `format`. 1: places.
    static let fetchVersion = 1
    static let zoneID = CKRecordZone.ID(zoneName: "Lore", ownerName: CKCurrentUserDefaultName)

    /// Where the JSON is written for uploading, one file per record.
    let assetFolder: URL

    /// The name of a book's lore record.
    static func recordID(of title: String) -> CKRecord.ID { recordID(of: title, as: BookLore.self) }

    /// A record's name: its type's prefix and the SHA-256 of the book's title, valid whatever the title holds.
    static func recordID<Record: SyncedRecord>(of title: String, as type: Record.Type) -> CKRecord.ID {
        let hash = SHA256.hash(data: Data(title.utf8)).map { String(format: "%02x", $0) }.joined()
        return CKRecord.ID(recordName: Record.namePrefix + hash, zoneID: zoneID)
    }

    /// The CloudKit record of `content`, over the server's last known copy of it when there is one, so it saves
    /// without a conflict.
    func record<Record: SyncedRecord>(for content: Record, over known: CKRecord?) throws -> CKRecord {
        let record = known ?? CKRecord(recordType: Record.recordType, recordID: content.recordID)
        try FileManager.default.createDirectory(at: assetFolder, withIntermediateDirectories: true)
        let file = assetFolder.appendingPathComponent(record.recordID.recordName + ".json")
        try JSONEncoder().encode(content.shared).write(to: file, options: .atomic)
        record["format"] = Self.format
        record["title"] = content.title
        record["sourceDigest"] = content.sourceDigest
        record["sourceDate"] = content.sourceDate.map { $0 as NSDate }
        record["readerVersion"] = Int64(content.readerVersion)
        record["importedAt"] = content.importedAt as NSDate
        record["lore"] = CKAsset(fileURL: file)
        return record
    }

    /// The lore a record holds.
    static func lore(in record: CKRecord) -> BookLore? { content(in: record) }

    /// What a record holds, without a location; nil when it is of another type or a later format, or its asset can't
    /// be read.
    static func content<Record: SyncedRecord>(in record: CKRecord, as type: Record.Type = Record.self) -> Record? {
        guard record.recordType == Record.recordType, !isLater(record),
              let file = (record["lore"] as? CKAsset)?.fileURL, let data = try? Data(contentsOf: file),
              let content = try? JSONDecoder().decode(Record.self, from: data) else { return nil }
        return content.shared
    }

    /// Whether a later version of the app wrote the record, in a format this one can't read.
    static func isLater(_ record: CKRecord) -> Bool {
        (record["format"] as? Int64 ?? 1) > format
    }

    /// Which reading of a book this is: of which PDF, by which reader.
    static func reading(of record: some BookRecord) -> String {
        reading(digest: record.sourceDigest, version: Int64(record.readerVersion))
    }

    static func reading(in record: CKRecord) -> String {
        reading(digest: record["sourceDigest"] as? String ?? "", version: record["readerVersion"] as? Int64 ?? 0)
    }

    private static func reading(digest: String, version: Int64) -> String {
        "\(version) \(digest)"
    }

    /// The title a record names.
    static func title(of record: CKRecord) -> String? {
        record["title"] as? String
    }
}

/// Which side keeps a book when the server already has a different record of it.
enum LoreConflict: Equatable {
    /// This device's record is better: save it again over the server's.
    case keepLocal
    /// The server's record is as good or better: merge it here.
    case takeServer

    static func resolve<Record: BookRecord>(local: Record?, server: Record?) -> LoreConflict {
        guard let server else { return .keepLocal }
        guard let local else { return .takeServer }
        return local.isPreferred(over: server) ? .keepLocal : .takeServer
    }
}

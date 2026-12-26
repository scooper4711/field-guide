import ArtExtraction
import Foundation

/// What was read from one book, and where it came from: which file (its digest) of which edition (its date), read by
/// which version of the rules. A book's lore (`BookLore`) and its places (`BookPlaces`) are kept and synced apart, by
/// the same rules.
public protocol BookRecord: Codable, Equatable, Sendable {
    var title: String { get }
    /// The PDF, for reading it again; nil once it can't be found.
    var location: FileReference? { get set }
    /// The PDF's SHA-256, in hexadecimal.
    var sourceDigest: String { get }
    /// When the PDF was last modified, from its own metadata: a reissue with errata has a later date.
    var sourceDate: Date? { get }
    var readerVersion: Int { get }
    var importedAt: Date { get }
}

/// How two records of one book, read on different devices, are settled.
extension BookRecord {
    /// Whether this record should replace `other`, a record of the same book. From the same PDF (the same digest), only
    /// a newer reader's record replaces it. From different PDFs, the newer edition wins (the later PDF date; a dated
    /// record beats one without a date), then the newer reader, then the later read, so reading an older PDF again
    /// doesn't replace a newer edition's lore.
    public func isPreferred(over other: Self) -> Bool {
        if sourceDigest == other.sourceDigest { return readerVersion > other.readerVersion }
        if sourceDate != other.sourceDate {
            return (sourceDate ?? .distantPast) > (other.sourceDate ?? .distantPast)
        }
        if readerVersion != other.readerVersion { return readerVersion > other.readerVersion }
        return importedAt > other.importedAt
    }

    /// The record as other devices get it: without where the PDF is on this one, which only this device can follow.
    public var shared: Self {
        var record = self
        record.location = nil
        return record
    }

    /// This record, from another device, as it replaces `existing` here, whose location stays when it leads to the
    /// same PDF; nil when `existing` is as good or better.
    func replacing(_ existing: Self?) -> Self? {
        if let existing, !isPreferred(over: existing) { return nil }
        var record = self
        record.location = existing?.sourceDigest == sourceDigest ? existing?.location : nil
        return record
    }
}

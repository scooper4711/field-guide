import CloudKit
import Foundation
import SourcebookLore

/// Where syncing queues changes for the engine to send: `CKSyncEngine`'s state, or a recorder in tests.
protocol LoreChangeQueue: Sendable {
    func saveZone()
    func saveRecords(_ recordIDs: [CKRecord.ID])
    /// Forgets saves that are queued.
    func removeSaves(_ recordIDs: [CKRecord.ID])
}

/// Fetches a zone from the start, beside the engine.
protocol LoreZoneFetcher: Sendable {
    /// Hands `page` every record of `zoneID`; throws when a page can't be fetched.
    func fetchAll(in zoneID: CKRecordZone.ID, page: @Sendable ([CKRecord]) async -> Void) async throws
}

/// Syncs the books' lore and places in a `LoreStore` through the user's private CloudKit database
/// (docs/specs/lore-sync): books read here are uploaded, books read on other devices are merged in, and conflicts are
/// settled by the merge rule.
public actor LoreSync {
    private let store: LoreStore
    private let coder: LoreRecordCoder
    private let stateFile: URL
    var state: LoreSyncState
    private var queue: (any LoreChangeQueue)?
    var engine: CKSyncEngine?
    /// Called with the titles whose lore arrived from another device.
    private let onChange: @Sendable ([String]) async -> Void

    init(store: LoreStore, folder: URL, onChange: @escaping @Sendable ([String]) async -> Void) {
        self.store = store
        coder = LoreRecordCoder(assetFolder: folder.appendingPathComponent("Lore Sync", isDirectory: true))
        stateFile = folder.appendingPathComponent("lore-sync-state.plist")
        var state = LoreSyncState.load(from: stateFile)
        if store.hasStartedOver {
            // The engine's change token is past the books that were lost here. Saved at once, since the store tells it
            // only at this launch, and iCloud may not be available now.
            state.fetchedVersion = nil
            try? state.save(to: stateFile)
        }
        self.state = state
        self.onChange = onChange
    }

    /// Sends changes to `queue`, and each book read here from now on; the first time, with the zone and every book,
    /// else with the books the server isn't known to hold as they are here. Those were read while the app was closed
    /// before they were sent, or while iCloud was off.
    func use(_ queue: any LoreChangeQueue, uploadingEverything: Bool) async {
        self.queue = queue
        await store.reportBooksRead { [weak self] title in Task { await self?.bookRead(title) } }
        if uploadingEverything {
            // The engine fetches the zone from the start now.
            state.fetchedVersion = LoreRecordCoder.fetchVersion
            saveState()
            await uploadEverything()
        } else {
            await uploadUnsettled()
        }
    }

    /// Uploads what was read here from the book.
    func bookRead(_ title: String) async {
        queue?.saveRecords(await localRecords().filter { $0.title == title }.map(\.recordID))
    }

    /// Queues the zone and every book, for a first sync or after the zone was deleted.
    func uploadEverything() async {
        queue?.saveZone()
        queue?.saveRecords(await localRecords().map(\.recordID))
    }

    /// Queues the books the server isn't known to hold as they are here.
    private func uploadUnsettled() async {
        queue?.saveRecords(await localRecords().filter { !state.isSettled($0) }.map(\.recordID))
    }

    /// The lore and places kept here, by title.
    private func localRecords() async -> [any SyncedRecord] {
        let kept = await store.records
        return (kept.books + kept.places as [any SyncedRecord]).sorted { $0.title < $1.title }
    }

    /// The record to send for a book. Nil when the book is no longer here, or when the server holds it in a later
    /// format: the save is forgotten then, or the engine would keep it queued forever.
    func record(for recordID: CKRecord.ID) async -> CKRecord? {
        let local = await localRecords().first { $0.recordID == recordID }
        guard let local, !state.isLater(recordID) else {
            queue?.removeSaves([recordID])
            return nil
        }
        return try? coder.record(for: local, over: state.knownRecord(recordID))
    }

    /// Merges records fetched from the server.
    func receive(_ records: [CKRecord]) async {
        records.forEach { state.remember($0) }
        saveState()
        await merge(records)
    }

    private func merge(_ records: [CKRecord]) async {
        let changed = (try? await store.merge(records.compactMap { LoreRecordCoder.content(in: $0) },
                                              places: records.compactMap { LoreRecordCoder.content(in: $0) })) ?? []
        if !changed.isEmpty { await onChange(changed) }
    }

    // MARK: Fetching again (named as in tabletop-kit's `SyncZoneHandler`)

    /// The zones whose records must all be fetched again, once: after an update taught the app records an earlier
    /// version skipped, since the engine's change token has moved past them.
    func zonesToRefetch() -> [CKRecordZone.ID] {
        (state.fetchedVersion ?? 0) < LoreRecordCoder.fetchVersion ? [LoreRecordCoder.zoneID] : []
    }

    /// Fetches those zones beside the engine, which keeps its state. A missing zone holds nothing to fetch; any other
    /// failure leaves the zone for the next start.
    func refetchZones(using fetcher: any LoreZoneFetcher) async {
        for zoneID in zonesToRefetch() {
            do {
                try await fetcher.fetchAll(in: zoneID) { await self.refetched($0) }
            } catch let error as CKError where error.code == .zoneNotFound {
                // Nothing was ever saved there: finished.
            } catch {
                continue
            }
            refetchFinished(zoneID)
        }
    }

    /// Merges a page of a refetched zone, and queues what is better here than on the server.
    func refetched(_ records: [CKRecord]) async {
        await receive(records)
        await uploadUnsettled()
    }

    func refetchFinished(_ zoneID: CKRecordZone.ID) {
        state.fetchedVersion = LoreRecordCoder.fetchVersion
        saveState()
    }

    /// Remembers the records the server saved.
    func saved(_ records: [CKRecord]) {
        records.forEach { state.remember($0) }
        saveState()
    }

    /// Settles saves the server refused.
    func settle(_ failures: [(record: CKRecord, error: CKError)]) async {
        var better: [CKRecord] = []
        for failure in failures {
            let recordID = failure.record.recordID
            switch failure.error.code {
            case .serverRecordChanged:
                guard let server = failure.error.serverRecord else { continue }
                state.remember(server)
                if state.isLater(recordID) { continue }
                switch await resolve(server) {
                case .keepLocal: queue?.saveRecords([recordID])
                case .takeServer: better.append(server)
                }
            case .zoneNotFound:
                queue?.saveZone()
                queue?.saveRecords([recordID])
            case .unknownItem:
                state.forget(recordID)
                queue?.saveRecords([recordID])
            default:
                break // CKSyncEngine retries network and throttling failures itself.
            }
        }
        saveState()
        await merge(better)
    }

    /// Which side keeps the book of a record the server holds.
    private func resolve(_ server: CKRecord) async -> LoreConflict {
        let title = LoreRecordCoder.title(of: server) ?? ""
        guard server.recordType == BookPlaces.recordType else {
            return .resolve(local: await store.books[title], server: LoreRecordCoder.lore(in: server))
        }
        return .resolve(local: await store.places[title], server: LoreRecordCoder.content(in: server))
    }

    /// Starts over after another account signed in: the server holds none of this device's books yet.
    func accountChanged(_ change: CKSyncEngine.Event.AccountChange.ChangeType) async {
        forgetServer()
        switch change {
        case .signIn, .switchAccounts: await uploadEverything()
        case .signOut: break
        @unknown default: break
        }
    }

    /// Uploads every book again when the lore zone was deleted, as resetting iCloud data does.
    func zonesDeleted(_ zoneIDs: [CKRecordZone.ID]) async {
        guard zoneIDs.contains(LoreRecordCoder.zoneID) else { return }
        forgetServer()
        await uploadEverything()
    }

    /// Forgets what the server held, after the account changed or the zone was deleted.
    func forgetServer() {
        state.forgetAll()
        saveState()
    }

    func saveState() {
        try? state.save(to: stateFile)
    }
}

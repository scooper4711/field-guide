import CloudKit
import Foundation
import SourcebookLore
import Testing
@testable import LoreSync

/// Hands over pages of records, then fails if told to.
private struct PageFetcher: LoreZoneFetcher {
    var pages: [[CKRecord]] = []
    var failure: CKError.Code?

    func fetchAll(in zoneID: CKRecordZone.ID, page: @Sendable ([CKRecord]) async -> Void) async throws {
        for records in pages { await page(records) }
        if let failure { throw CKError(failure) }
    }
}

@Suite("Syncing places, and records of later versions")
struct PlaceSyncTests {
    let folder: URL
    let queue = RecordingQueue()
    let log = ChangeLog()

    init() throws {
        folder = try LoreFixture.folder()
    }

    /// Syncing, as at a launch after the first, over a store holding `books` and `places`.
    func sync(books: [BookLore] = [], places: [BookPlaces] = []) async throws -> (LoreSync, LoreStore) {
        let store = try await LoreFixture.store(in: folder.appendingPathComponent("Store"), holding: books,
                                                places: places)
        return (await launch(over: store), store)
    }

    func launch(over store: LoreStore) async -> LoreSync {
        let log = log
        let sync = LoreSync(store: store, folder: folder) { await log.add($0) }
        await sync.use(queue, uploadingEverything: false)
        return sync
    }

    func server(_ content: some SyncedRecord, format: Int64? = 1) throws -> CKRecord {
        let coder = LoreRecordCoder(assetFolder: folder.appendingPathComponent("Server"))
        let record = try coder.record(for: content, over: nil)
        record["format"] = format
        return record
    }

    @Test("A book's lore and its places are two records, which don't meet")
    func twoRecords() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (lore, places) = (LoreFixture.lore(title: "Both"), LoreFixture.places(title: "Both"))
        let (sync, _) = try await sync(books: [lore], places: [places])
        #expect(Set(queue.records) == [lore.recordID, places.recordID] && lore.recordID != places.recordID)
        let record = try #require(await sync.record(for: places.recordID))
        #expect(record.recordType == "PlaceLore" && record["format"] as? Int64 == 1)
        #expect(LoreRecordCoder.content(in: record) == places)
        #expect(LoreRecordCoder.lore(in: record) == nil)
        queue.forgetQueued()
        await sync.bookRead("Both")
        #expect(Set(queue.records) == [lore.recordID, places.recordID])
    }

    @Test("Places from another device are merged and reported, and conflicts settled as for lore")
    func receives() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (sync, store) = try await sync(places: [LoreFixture.places()])
        let newer = LoreFixture.places(digest: "errata", edition: 9, paragraph: "Flatter.")
        await sync.receive([try server(newer)])
        #expect(await store.places["Test World"] == newer)
        #expect(await log.titles == ["Test World"])
        queue.forgetQueued()
        let older = try server(LoreFixture.places(digest: "old", edition: -9))
        await sync.settle([(older, LoreSyncTests.changed(older))])
        #expect(queue.records == [newer.recordID])
        #expect(await store.places["Test World"] == newer)
    }

    @Test("A record without a format is read, as every version until now wrote it")
    func withoutFormat() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (sync, store) = try await sync()
        await sync.receive([try server(LoreFixture.lore(), format: nil)])
        #expect(await store.books["Test Gods"] == LoreFixture.lore())
    }

    @Test("A record in a later format is neither merged nor saved over, whichever way it was met",
          arguments: [true, false])
    func laterFormat(isFetched: Bool) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let mine = LoreFixture.places(digest: "mine", edition: 9)
        let (sync, store) = try await sync(places: [mine])
        #expect(queue.records == [mine.recordID])
        // Of a newer edition, so only its format keeps it out.
        let later = try server(LoreFixture.places(digest: "later", edition: 99), format: LoreRecordCoder.format + 1)
        if isFetched {
            await sync.receive([later])
        } else {
            await sync.settle([(later, LoreSyncTests.changed(later))])
        }
        #expect(await store.places["Test World"] == mine)
        // The save that was queued before is dropped, or it would stay queued.
        #expect(await sync.record(for: mine.recordID) == nil)
        #expect(queue.records.isEmpty)
        // Also after the next launch.
        let next = await launch(over: store)
        #expect(queue.records.isEmpty)
        #expect(await next.record(for: mine.recordID) == nil)
        // A record this version can read ends it.
        await next.receive([try server(LoreFixture.places(digest: "mine", edition: 9))])
        #expect(await next.record(for: mine.recordID) != nil)
    }

    @Test("A save without a book is dropped from the queue")
    func missingBook() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (sync, _) = try await sync()
        let gone = LoreFixture.places(title: "Gone").recordID
        queue.saveRecords([gone])
        #expect(await sync.record(for: gone) == nil)
        #expect(queue.records.isEmpty)
    }

    @Test("After an update, what an earlier version skipped is fetched once, and what is better here is sent")
    func refetches() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let better = LoreFixture.lore(digest: "new", edition: 9)
        let (sync, store) = try await sync(books: [better])
        #expect(await sync.zonesToRefetch() == [LoreRecordCoder.zoneID])
        queue.forgetQueued()
        let pages = [[try server(LoreFixture.lore(digest: "old"))], [try server(LoreFixture.places())]]
        await sync.refetchZones(using: PageFetcher(pages: pages))
        #expect(await store.places["Test World"] == LoreFixture.places())
        #expect(await store.books["Test Gods"] == better)
        #expect(Set(queue.records) == [better.recordID] && queue.zones == 0)
        #expect(await sync.zonesToRefetch().isEmpty)
        #expect(await launch(over: store).zonesToRefetch().isEmpty)
    }

    @Test("A fetch that broke off is tried again at the next start; a missing zone is finished")
    func refetchFails() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (sync, store) = try await sync()
        await sync.refetchZones(using: PageFetcher(pages: [[try server(LoreFixture.places())]],
                                                   failure: .networkFailure))
        #expect(await store.places.count == 1)
        #expect(await launch(over: store).zonesToRefetch() == [LoreRecordCoder.zoneID])
        await sync.refetchZones(using: PageFetcher(failure: .zoneNotFound))
        #expect(await sync.zonesToRefetch().isEmpty)
    }

    @Test("After a damaged file was set aside, everything is fetched again, once", arguments: ["lore", "places"])
    func refetchesWhatWasLost(name: String) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (sync, _) = try await sync(books: [LoreFixture.lore()], places: [LoreFixture.places()])
        await sync.refetchZones(using: PageFetcher(pages: [[]]))
        #expect(await sync.zonesToRefetch().isEmpty)
        let storeFolder = folder.appendingPathComponent("Store")
        try Data("damaged".utf8).write(to: storeFolder.appendingPathComponent("\(name).json"))
        let damaged = await launch(over: try LoreStore(folder: storeFolder))
        #expect(await damaged.zonesToRefetch() == [LoreRecordCoder.zoneID])
        // Not told again by the store, but still to do.
        let next = await launch(over: try LoreStore(folder: storeFolder))
        #expect(await next.zonesToRefetch() == [LoreRecordCoder.zoneID])
        await next.refetchZones(using: PageFetcher(pages: [[]]))
        #expect(await next.zonesToRefetch().isEmpty)
    }

    @Test("What was lost at a launch without iCloud is fetched at the next with it")
    func refetchesWhatWasLostWithoutICloud() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (sync, _) = try await sync(books: [LoreFixture.lore()])
        await sync.refetchZones(using: PageFetcher(pages: [[]]))
        #expect(await sync.zonesToRefetch().isEmpty)
        let storeFolder = folder.appendingPathComponent("Store")
        try Data("damaged".utf8).write(to: storeFolder.appendingPathComponent("lore.json"))
        _ = LoreSync(store: try LoreStore(folder: storeFolder), folder: folder) { _ in }
        let next = await launch(over: try LoreStore(folder: storeFolder))
        #expect(await next.zonesToRefetch() == [LoreRecordCoder.zoneID])
    }

    @Test("A first sync fetches everything by itself")
    func firstSync() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (sync, _) = try await sync()
        await sync.use(queue, uploadingEverything: true)
        #expect(await sync.zonesToRefetch().isEmpty)
    }
}

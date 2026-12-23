import Foundation
import SourcebookLore
import TablesideShared
import Testing
@testable import FieldGuideUI

@Suite("Getting a sourcebook through Scrollkeeper")
@MainActor
struct SourcebookStepTests {
    private nonisolated static let sku = "PZO13003E"

    /// Scrollkeeper's shared folder, with one title in its library list.
    private struct Library {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Scrollkeeper-\(UUID())")

        init(isDownloaded: Bool) throws {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try list(isDownloaded: isDownloaded)
        }

        func list(isDownloaded: Bool) throws {
            let title = ScrollkeeperLibrary.Title(sku: sku, title: "Divine Mysteries", kind: "Rulebooks",
                                                  gameSystem: "Pathfinder 2E", downloaded: isDownloaded, editions: [])
            let library = ScrollkeeperLibrary(generatedAt: Date(), downloadFolder: .init(isShared: true),
                                              titles: [title])
            try library.encoded().write(to: folder.appendingPathComponent(ScrollkeeperLibrary.fileName))
        }

        func remove() { try? FileManager.default.removeItem(at: folder) }
    }

    private static func launcher(isPad: Bool, installed: Bool = true) -> ScrollkeeperLinkTests.FakeLauncher {
        let launcher = ScrollkeeperLinkTests.FakeLauncher()
        launcher.takesRequests = !isPad
        launcher.installed = installed
        return launcher
    }

    private static func row(sku: String? = sku, downloadURL: URL? = nil) -> SourcebookRow {
        SourcebookRow(book: Sourcebook(title: "Divine Mysteries", sku: sku, downloadURL: downloadURL, supplies: []),
                      counts: .init(), read: nil)
    }

    @Test("A book the user owns is downloaded, processed or left to Scrollkeeper", arguments: [
        (true, true, false, SourcebookStep.download(sku: sku)), (true, true, true, .process),
        (true, false, false, .downloadInScrollkeeper), (true, false, true, .process),
        (false, true, false, .download(sku: sku)), (false, true, true, .download(sku: sku))
    ])
    func owned(isPad: Bool, installed: Bool, isDownloaded: Bool, step: SourcebookStep) throws {
        let library = try Library(isDownloaded: isDownloaded)
        defer { library.remove() }
        let link = ScrollkeeperLink(launcher: Self.launcher(isPad: isPad, installed: installed))
        link.readSharedLibrary(in: library.folder)
        #expect(link.step(for: Self.row()) == step)
    }

    @Test("A book the user doesn't own is free, not theirs, or unknown")
    func notOwned() throws {
        let library = try Library(isDownloaded: false)
        defer { library.remove() }
        let link = ScrollkeeperLink(launcher: Self.launcher(isPad: true))
        #expect(link.step(for: Self.row()) == .addPDFs)
        link.readSharedLibrary(in: library.folder)
        #expect(link.step(for: Self.row(sku: "PZO9999E")) == .notOwned)
        #expect(link.step(for: Self.row(sku: nil)) == .addPDFs)
        let page = try #require(URL(string: "https://example.com/free"))
        #expect(link.step(for: Self.row(sku: "PZO9999E", downloadURL: page)) == .get(page))
    }

    @Test("On the iPad Scrollkeeper comes forward to download the book, and is asked for nothing else")
    func bringsScrollkeeperForward() {
        let launcher = Self.launcher(isPad: true)
        let link = ScrollkeeperLink(launcher: launcher)
        link.requestIndex()
        link.download(sku: Self.sku)
        #expect(launcher.openedInFront.map(\.absoluteString)
            == ["scrollkeeper://download?sku=PZO13003E&app=fieldguide"])
        #expect(launcher.opened.isEmpty && link.requested == nil)
    }

    @Test("Back from Scrollkeeper, the book is read once it has been downloaded, and only once")
    func arrivals() throws {
        let library = try Library(isDownloaded: false)
        defer { library.remove() }
        let link = ScrollkeeperLink(launcher: Self.launcher(isPad: true))
        #expect(!link.takeArrivals(in: library.folder))
        link.download(sku: Self.sku)
        #expect(!link.takeArrivals(in: library.folder), "Still downloading")
        #expect(link.step(for: Self.row()) == .download(sku: Self.sku))
        try library.list(isDownloaded: true)
        #expect(link.takeArrivals(in: library.folder))
        #expect(!link.takeArrivals(in: library.folder))
    }
}

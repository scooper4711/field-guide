#if DEBUG
import Foundation
import SourcebookLore
import SourcebookLoreTestSupport
import Testing
@testable import FieldGuideUI

@Suite("The sourcebook a UI test gives the app at launch", .serialized)
@MainActor
struct LaunchSourcebookTests {
    @Test("Without the variable there is none")
    func none() {
        #expect(LaunchSourcebook(environment: [:]) == nil)
    }

    @Test("The book is read into a store of its own, empty at each launch, and nothing syncs")
    func readsTheBook() async throws {
        let (_, folder) = try SourcebookModelTests.emptyModel()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("\(SampleSourcebook.pathfinder.title).pdf")
        #expect(SampleSourcebook.pathfinder.document()?.write(to: file) == true)
        let book = try #require(LaunchSourcebook(environment: ["FIELD_GUIDE_SOURCEBOOK": file.path]))
        let model = book.model()
        let store = URL.temporaryDirectory.appendingPathComponent("Launch Sourcebook")
        defer { try? FileManager.default.removeItem(at: store) }
        #expect(FileManager.default.fileExists(atPath: store.path))
        #expect(model.books.isEmpty)
        await book.read(into: model, subjects: SourcebookModelTests.Sample.subjects)
        #expect(model.world.entries.map(\.name) == WorldCategoryTests.names)
        await model.startSync(containerIdentifier: "iCloud.test")
        #expect(model.syncStatus == .unsupported)
        let next = book.model()
        await next.refresh(subjects: SourcebookModelTests.Sample.subjects)
        #expect(next.books.isEmpty && next.world.entries.isEmpty)
    }
}
#endif

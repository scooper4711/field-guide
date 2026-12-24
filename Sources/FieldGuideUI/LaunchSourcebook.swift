import FieldGuideKit
import Foundation
import SourcebookLore

#if DEBUG
/// A sourcebook the app reads at launch, named by `FIELD_GUIDE_SOURCEBOOK`, for UI tests: a simulator has none. The
/// app then has a lore store of its own, in a temporary folder, and starts no sync, so a test neither sees nor changes
/// what the user has. Not in store builds.
struct LaunchSourcebook {
    let file: URL
    private let folder = URL.temporaryDirectory.appendingPathComponent("Launch Sourcebook")

    /// Nil without the variable.
    init?(environment: [String: String] = ProcessInfo.processInfo.environment) {
        guard let path = environment["FIELD_GUIDE_SOURCEBOOK"] else { return nil }
        file = URL(filePath: path)
    }

    /// A model over an empty store. Without a folder of its own the model doesn't sync.
    @MainActor
    func model() -> SourcebookModel {
        removeStore()
        return SourcebookModel(store: try? LoreStore(folder: folder))
    }

    /// Reads the book into `model`, which keeps showing it once its store is gone.
    @MainActor
    func read(into model: SourcebookModel, subjects: LoreSubjects) async {
        await model.addFiles([file], subjects: subjects)
        removeStore()
    }

    private func removeStore() {
        try? FileManager.default.removeItem(at: folder)
    }
}
#endif

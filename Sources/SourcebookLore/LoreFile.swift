import Foundation

/// A JSON file of the lore store.
struct LoreFile<Content: Codable> {
    let url: URL

    /// What the file holds, and whether it was set aside; no content without a file. One whose
    /// content can't be read is set aside, so nothing is written over it. Throws when the file is there but can't be
    /// opened, as while the device is locked.
    func load() throws -> (content: Content?, wasSetAside: Bool) {
        guard FileManager.default.fileExists(atPath: url.path) else { return (nil, false) }
        let data = try Data(contentsOf: url)
        if let content = try? JSONDecoder().decode(Content.self, from: data) { return (content, false) }
        try setAside()
        return (nil, true)
    }

    func save(_ content: Content) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try encoder.encode(content).write(to: url, options: .atomic)
    }

    /// Renames the file to a free name beside it, as Scrollkeeper does with its own. It is never deleted.
    private func setAside() throws {
        let name = url.deletingPathExtension().lastPathComponent
        let folder = url.deletingLastPathComponent()
        let free = (1...).lazy.map { folder.appendingPathComponent("\(name)-unreadable-\($0).json") }
            .first { !FileManager.default.fileExists(atPath: $0.path) }
        if let free { try FileManager.default.moveItem(at: url, to: free) }
    }
}

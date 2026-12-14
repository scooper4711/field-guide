import Foundation
import Testing
@testable import FieldGuideUI

/// The data's folders are worked out without asking the file system: the entry list asks for them once per row,
/// thousands of times while iOS launches the app in the background (#205). A folder that doesn't exist shows it:
/// asked, the file system would say it isn't a folder, and the URL would end without a slash.
@Suite("Data location")
struct DataLocationTests {
    private let data = DataLocation(folder: URL(fileURLWithPath: "/no-such-folder/Generated", isDirectory: true))

    @Test("Folders are folders without the file system saying so")
    func folders() {
        for folder in [data.images, data.fonts, data.creatures, data.cardArt, data.skinArt] {
            #expect(folder.hasDirectoryPath, "\(folder.path)")
        }
    }

    @Test("The catalog is a file")
    func catalog() {
        #expect(!data.catalog.hasDirectoryPath)
        #expect(data.catalog.lastPathComponent == "catalog.sqlite")
    }

    @Test("Folders sit in the data's folder")
    func places() {
        #expect(data.images.path == "/no-such-folder/Generated/Images")
        #expect(data.fonts.path == "/no-such-folder/Generated/Fonts")
    }
}

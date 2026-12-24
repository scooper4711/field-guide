import XCTest

/// Field Guide's sample sourcebook, from the repository: a simulator reads the Mac's files.
enum SampleSourcebook {
    /// What the sample's every text opens with.
    static let marker = "This lore has been imported from the sample PDF"

    /// Has the app read the Pathfinder sample at launch, into a store of its own.
    @MainActor
    static func add(to app: XCUIApplication) {
        let repository = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../..").standardized
        let file = repository.appending(path: "Resources/Review/Field Guide Sample Monster Core.pdf")
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), "\(file.path) is missing")
        app.launchEnvironment["FIELD_GUIDE_SOURCEBOOK"] = file.path
    }
}

import XCTest

/// The first launch after an install, on an iPad held upright (#276). XCTest runs its classes by name, and this one's
/// comes first: once another test has launched the app, it starts faster, and what went wrong here no longer does.
final class AppFirstLaunchUITests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only an iPad shows several columns.")
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func testTheCategoriesShow() {
        let app = XCUIApplication()
        app.launch()
        let bestiary = app.collectionViews["Sidebar"].staticTexts["Bestiary"]
        XCTAssertTrue(bestiary.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(bestiary.isHittable, "The categories are there but covered or off screen.")
    }
}

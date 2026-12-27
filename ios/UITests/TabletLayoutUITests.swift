import XCTest

/// On an iPad the columns get a compact width of their own, yet the app keeps its iPad layout: with the sidebar hidden,
/// the list has the system switch.
final class TabletLayoutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only an iPad shows several columns.")
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
        app.launch()
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    /// The switch shows once: above the list while the sidebar is hidden, and in the sidebar while it shows (#48). An
    /// entry opened at launch hides the sidebar. Without one, the app may still be bringing the sidebar out.
    func testTheListHasTheSystemSwitchWhileTheSidebarIsHidden() {
        app.terminate()
        app.launchEnvironment["FIELD_GUIDE_SELECT"] = "Compendium.pf2e.ancestries.Item.PgKmsA2aKdbLU6O0"
        app.launch()
        let inList = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "System")).firstMatch
        XCTAssertTrue(inList.waitForExistence(timeout: 30), app.debugDescription)

        // iOS 18 names the button for neither.
        app.buttons.matching(NSPredicate(format: "label IN %@", ["Show Sidebar", "ToggleSidebar"])).firstMatch.tap()
        let inSidebar = app.collectionViews["Sidebar"].buttons["Starfinder"]
        XCTAssertTrue(inSidebar.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(inList.waitForNonExistence(timeout: 15), "The switch shows twice.")
    }

    /// In portrait the side columns are hidden by default, which with nothing chosen left only an empty page (#42).
    func testPortraitWithNothingChosenShowsTheCategories() {
        app.terminate()
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        // On the iPad the categories are rows of text in the sidebar. When the last test left the Bestiary chosen, the
        // list behind the sidebar has that title too (#254).
        let bestiary = app.collectionViews["Sidebar"].staticTexts["Bestiary"]
        XCTAssertTrue(bestiary.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(bestiary.isHittable, "The categories are there but covered or off screen.")
    }
}

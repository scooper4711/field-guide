import XCTest

/// A link to another entry opens it in a popover beside the link; the popover's Open shows the entry as if chosen in
/// the sidebar, and Back returns to the page the link was on.
final class LinkPopoverUITests: XCTestCase {
    /// The Fear spell, whose outcomes link to the Frightened and Fleeing conditions.
    private static let fear = "Compendium.pf2e.spells-srd.Item.4koZzrnMXhhosn0D"
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["FIELD_GUIDE_SELECT"] = Self.fear
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    func testOpenAndBackInLandscape() {
        XCUIDevice.shared.orientation = .landscapeLeft
        openFrightenedAndGoBack()
    }

    func testOpenAndBackInPortrait() {
        XCUIDevice.shared.orientation = .portrait
        openFrightenedAndGoBack()
    }

    /// The pages follow the system's text size (#265), and the popover still fits on the screen.
    func testOpenAndBackAtTheLargestText() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        openFrightenedAndGoBack()
        // A line of the page is about 25 points high at the normal size.
        let link = app.webViews.links["Fleeing"].firstMatch
        XCTAssertGreaterThan(link.frame.height, 40, "The page's text didn't grow.")
    }

    private func openFrightenedAndGoBack() {
        app.launch()
        let link = app.webViews.links["Frightened 1"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 15), app.debugDescription)
        link.tap()
        let open = app.buttons["Open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 10), app.debugDescription)
        // The popover shows the condition's page, not just an empty bubble.
        let condition = app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "gripped by fear"))
        XCTAssertTrue(condition.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        keepScreenshot()
        // All of it fits on the screen: an iPhone's sheet is narrower than a popover.
        let screen = app.windows.firstMatch.frame
        for frame in [open.frame, condition.firstMatch.frame] {
            XCTAssertGreaterThanOrEqual(frame.minX, screen.minX, app.debugDescription)
            XCTAssertLessThanOrEqual(frame.maxX, screen.maxX, app.debugDescription)
        }
        // The spell's page stays under the popover.
        XCTAssertTrue(app.webViews.links["Fleeing"].firstMatch.exists, app.debugDescription)
        open.tap()
        XCTAssertTrue(open.waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(app.webViews.links["Fleeing"].firstMatch.waitForExistence(timeout: 3), app.debugDescription)
        // An iPhone's own Back leads to the list, so the app's has another name there.
        let isPhone = UIDevice.current.userInterfaceIdiom == .phone
        let back = app.buttons[isPhone ? "Back to Previous Entry" : "Back"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 10), app.debugDescription)
        keepScreenshot()
        back.tap()
        XCTAssertTrue(app.webViews.links["Fleeing"].firstMatch.waitForExistence(timeout: 15), app.debugDescription)
    }

    private func keepScreenshot() {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Popover"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

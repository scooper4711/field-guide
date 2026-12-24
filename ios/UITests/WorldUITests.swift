import XCTest

/// The World category, from the sample sourcebook's places (#224): it appears once the book is read, a region opens,
/// its link opens a place, and Back returns to the region.
final class WorldUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-system", "pf2e", "-category", "spells"]
        SampleSourcebook.add(to: app)
    }

    func testARegionLinksToItsPlacesAndBackReturns() {
        app.launch()
        openWorld()
        // The first region's row; its name also stands in the heading and under its places.
        let region = app.staticTexts["Region"].firstMatch
        XCTAssertTrue(region.waitForExistence(timeout: 15), app.debugDescription)
        keepScreenshot(named: "world-list")
        region.tap()
        let place = app.webViews.links["Nidal"].firstMatch
        XCTAssertTrue(place.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(app.navigationBars["Old Cheliax"].exists, app.debugDescription)
        keepScreenshot(named: "world-region")
        place.tap()
        let open = app.buttons["Open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 10), app.debugDescription)
        open.tap()
        XCTAssertTrue(app.navigationBars["Nidal"].waitForExistence(timeout: 15), app.debugDescription)
        // The page's name shows before its text. The region's page has no such heading.
        let text = app.webViews.staticTexts["Placeholder History"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 30), app.debugDescription)
        keepScreenshot(named: "world-place")
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Old Cheliax"].waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(place.waitForExistence(timeout: 15), app.debugDescription)
    }

    /// Taps World, the last category, which appears when the sample has been read and may be below the screen's edge.
    private func openWorld() {
        XCTAssertTrue(app.staticTexts["GM Screen"].firstMatch.waitForExistence(timeout: 30), app.debugDescription)
        let world = app.staticTexts["World"].firstMatch
        for _ in 0..<10 where !(world.waitForExistence(timeout: 3) && world.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(world.exists, app.debugDescription)
        world.tap()
    }

    private func keepScreenshot(named name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}

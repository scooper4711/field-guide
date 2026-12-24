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
        uncover(region)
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
        showCategories()
        let world = app.staticTexts["World"].firstMatch
        for _ in 0..<10 {
            if world.waitForExistence(timeout: 3), world.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(world.exists, app.debugDescription)
        world.tap()
    }

    /// An iPad held upright can hide the sidebar on its first launch after an install.
    private func showCategories() {
        let gmScreen = app.staticTexts["GM Screen"].firstMatch
        if gmScreen.waitForExistence(timeout: 15) { return }
        sidebarButton.tap()
        XCTAssertTrue(gmScreen.waitForExistence(timeout: 15), app.debugDescription)
    }

    /// Closes the sidebar when it lies over the list, as on an 11-inch iPad held upright: a tap on a row would choose
    /// a category instead. A tap on the dimmed page beside it closes it; its own button can't always be tapped.
    private func uncover(_ row: XCUIElement) {
        guard !row.isHittable else { return }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.75)).tap()
        let uncovered = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: row)
        XCTAssertEqual(XCTWaiter().wait(for: [uncovered], timeout: 10), .completed, app.debugDescription)
    }

    private var sidebarButton: XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == %@ OR label CONTAINS[c] %@", "ToggleSidebar", "Sidebar"))
            .firstMatch
    }

    private func keepScreenshot(named name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}

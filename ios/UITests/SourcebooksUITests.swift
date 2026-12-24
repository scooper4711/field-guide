import XCTest

/// The Sourcebooks screen's search narrows the list to the books with the words typed in their names (#249).
final class SourcebooksUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testSearchFindsABookByWordsOfItsName() {
        let app = XCUIApplication()
        app.launchArguments += ["-system", "pf2e", "-category", "spells", "-sourcebookFilter", "all"]
        app.launch()
        let sourcebooks = app.buttons["Sourcebooks"].firstMatch
        XCTAssertTrue(sourcebooks.waitForExistence(timeout: 30), app.debugDescription)
        sourcebooks.tap()
        let search = app.searchFields["Search names"].firstMatch
        XCTAssertTrue(app.buttons["Add PDFs…"].waitForExistence(timeout: 15), app.debugDescription)
        keepScreenshot(named: "sourcebooks")
        search.tap()
        search.typeText("core monster")
        XCTAssertTrue(app.staticTexts["Pathfinder Monster Core"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(app.buttons["Add PDFs…"].exists, "The rest of the screen hides the matches")
        keepScreenshot(named: "search")
        search.typeText(" xyz")
        XCTAssertTrue(app.staticTexts["No sourcebooks match “core monster xyz”."].waitForExistence(timeout: 5),
                      app.debugDescription)
        keepScreenshot(named: "no-match")
    }

    /// At a large text size the buttons stand under each other; side by side they broke inside words (#240).
    func testButtonsStandUnderEachOtherAtALargeTextSize() {
        let app = XCUIApplication()
        app.launchArguments += ["-system", "pf2e", "-category", "spells", "-UIPreferredContentSizeCategoryName",
                                "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        let sourcebooks = app.buttons["Sourcebooks"].firstMatch
        XCTAssertTrue(sourcebooks.waitForExistence(timeout: 30), app.debugDescription)
        sourcebooks.tap()
        XCTAssertTrue(app.navigationBars["Sourcebooks"].waitForExistence(timeout: 15), app.debugDescription)
        let buttons = ["Import from Scrollkeeper…", "Add PDFs…", "Check Again"].map { app.buttons[$0].firstMatch }
        // The introduction above the buttons fills a small screen at this size.
        for _ in 0..<4 where !buttons[2].isHittable { app.swipeUp(velocity: .slow) }
        keepScreenshot(named: "large-text")
        for (upper, lower) in zip(buttons, buttons.dropFirst()) {
            XCTAssertGreaterThanOrEqual(lower.frame.minY, upper.frame.maxY, app.debugDescription)
        }
    }

    private func keepScreenshot(named name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}

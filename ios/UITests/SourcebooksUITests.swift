import XCTest

/// The Sourcebooks screen's search narrows the list to the books with the words typed in their names (#249).
final class SourcebooksUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testSearchFindsABookByWordsOfItsName() {
        let app = XCUIApplication()
        app.launchArguments += ["-system", "pf2e", "-category", "bestiary", "-sourcebookFilter", "all"]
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
        XCTAssertFalse(app.staticTexts["Pathfinder Bestiary"].exists, "A book without the words is still listed")
        XCTAssertFalse(app.buttons["Add PDFs…"].exists, "The rest of the screen hides the matches")
        keepScreenshot(named: "search")
        search.typeText(" xyz")
        XCTAssertTrue(app.staticTexts["No sourcebooks match “core monster xyz”."].waitForExistence(timeout: 5),
                      app.debugDescription)
        keepScreenshot(named: "no-match")
    }

    private func keepScreenshot(named name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}

import XCTest

/// The filters open from the list's Filters button in a sheet, on the iPad in the middle of the screen: typing part of a
/// trait suggests it, a suggestion becomes a chip, and the list narrows to it; Clear Filters lists everything again.
final class FilterPopoverUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-system", "pf2e", "-category", "equipment"]
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    func testATypedTraitNarrowsTheList() {
        app.launch()
        app.openListOnPhone(of: "Equipment")
        let count = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9,.  ]+ of [0-9,.  ]+"))
            .firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 15), app.debugDescription)
        let everything = count.label
        app.buttons["Filters"].firstMatch.tap()
        let field = app.textFields["Traits Field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        field.tap()
        field.typeText("agil")
        let suggestion = app.buttons["Agile"].firstMatch
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5), app.debugDescription)
        suggestion.tap()
        XCTAssertTrue(app.buttons["Remove Agile"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertNotEqual(count.label, everything, app.debugDescription)
        app.buttons["FilterView.clear"].tap()
        XCTAssertFalse(app.buttons["Remove Agile"].waitForExistence(timeout: 2), app.debugDescription)
        XCTAssertEqual(count.label, everything, app.debugDescription)
    }

    /// The deities' last filter opens its suggestions above the keyboard (#256). Held sideways, both an iPad (A16) and an
    /// iPhone SE had them behind it. A simulator with a hardware keyboard shows none, and that fails here.
    func testSuggestionsStayAboveTheKeyboard() {
        app.launchArguments = ["-system", "pf2e", "-category", "deities"]
        app.launch()
        app.openListOnPhone(of: "Deities")
        let filters = app.buttons["Filters"].firstMatch
        XCTAssertTrue(filters.waitForExistence(timeout: 15), app.debugDescription)
        filters.tap()
        let field = app.textFields["Favored Weapon Field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        field.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10), "No keyboard on the screen: \(app.debugDescription)")
        field.typeText("spear")
        let lowest = app.buttons["Longspear"].firstMatch
        XCTAssertTrue(lowest.waitForExistence(timeout: 5), app.debugDescription)
        let deadline = Date(timeIntervalSinceNow: 5)
        while lowest.frame.maxY > keyboard.frame.minY, Date() < deadline { Thread.sleep(forTimeInterval: 0.2) }
        XCTAssertLessThanOrEqual(lowest.frame.maxY, keyboard.frame.minY, "The keyboard covers the suggestions")
    }

    /// The filters' sheet, on the iPad sized to them, closes with Done (#152).
    func testDoneClosesTheFiltersSheet() {
        app.launch()
        app.openListOnPhone(of: "Equipment")
        let filters = app.buttons["Filters"].firstMatch
        XCTAssertTrue(filters.waitForExistence(timeout: 15), app.debugDescription)
        filters.tap()
        let done = app.buttons["FilterView.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), app.debugDescription)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "filters-sheet"
        shot.lifetime = .keepAlways
        add(shot)
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "Done left the filters open")
    }
}

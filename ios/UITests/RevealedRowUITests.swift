import XCTest

/// After a link's Open, the list shows the opened entry's whole row, clear of the bars.
final class RevealedRowUITests: XCTestCase {
    /// The Dwarf ancestry, whose Details link to the heritage Death Warden Dwarf, far down another category's list.
    private static let dwarf = "Compendium.pf2e.ancestries.Item.BYj5ZvlXZdpaEgA6"
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["FIELD_GUIDE_SELECT"] = Self.dwarf
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    func testTheOpenedRowShowsInTheList() {
        app.launch()
        let details = app.segmentedControls.buttons["Details"]
        XCTAssertTrue(details.waitForExistence(timeout: 15), app.debugDescription)
        details.tap()
        let link = app.webViews.links["Death Warden Dwarf"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 15), app.debugDescription)
        link.tap()
        let open = app.buttons["Open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 10), app.debugDescription)
        open.tap()
        let count = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9,.]+ of [0-9,.]+")).firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 10), app.debugDescription)
        let row = app.cells.containing(NSPredicate(format: "label == %@", "Death Warden Dwarf")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertGreaterThanOrEqual(row.frame.minY, count.frame.maxY, app.debugDescription)
        XCTAssertLessThanOrEqual(row.frame.maxY, app.windows.firstMatch.frame.maxY, app.debugDescription)
    }
}

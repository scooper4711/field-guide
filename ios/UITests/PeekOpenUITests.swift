import XCTest

/// A link's popover opens toward the larger part of the page, with Open on the edge beside the link, where it stays
/// while the popover grows to its page's height (#171).
final class PeekOpenUITests: XCTestCase {
    /// The Dwarf ancestry, whose Details link to the heritage Death Warden Dwarf.
    private static let dwarf = "Compendium.pf2e.ancestries.Item.BYj5ZvlXZdpaEgA6"
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["FIELD_GUIDE_SELECT"] = Self.dwarf
    }

    func testOpenStaysBesideTheLinkWhileThePopoverGrows() {
        app.launch()
        let details = app.segmentedControls.buttons["Details"]
        XCTAssertTrue(details.waitForExistence(timeout: 60), app.debugDescription)
        details.tap()
        let link = app.webViews.links["Death Warden Dwarf"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 60), app.debugDescription)
        link.tap()
        let open = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "peek-open")).firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 30), app.debugDescription)
        let first = open.frame
        XCTAssertTrue(app.buttons["peek-open"].waitForExistence(timeout: 30), "the popover's page never laid out")
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(open.frame.minY, first.minY, accuracy: 1, "Open moved while the popover grew")
        assertOpenIsBeside(link, open: open)
    }

    /// Below a link in the upper half of the page, above one in the lower half.
    private func assertOpenIsBeside(_ link: XCUIElement, open: XCUIElement) {
        let page = app.webViews.firstMatch.frame
        if link.frame.midY < page.midY {
            XCTAssertGreaterThan(open.frame.minY, link.frame.maxY, "a link in the upper half opens its popover below")
        } else {
            XCTAssertLessThan(open.frame.maxY, link.frame.minY, "a link in the lower half opens its popover above")
        }
    }
}

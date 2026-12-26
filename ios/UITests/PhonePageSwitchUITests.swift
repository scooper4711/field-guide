import XCTest

/// On an iPhone, a page's switch (such as Overview | Lore) keeps its full width in the navigation bar beside a long
/// name and the buttons there.
final class PhonePageSwitchUITests: XCTestCase {
    /// Deities with long names whose lore comes with the app, so they have the switch without a sourcebook.
    private static let pathOfTheHeavens = "Compendium.pf2e.deities.Item.VG51y4FbTLdeGHZB"
    private static let pillarsOfKnowledge = "Pillars of Knowledge"
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "Only an iPhone's bar is this narrow.")
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["FIELD_GUIDE_SELECT"] = Self.pathOfTheHeavens
    }

    func testTheSwitchKeepsItsWidthBesideALongName() {
        app.launch()
        assertTheSwitchIsReadable(on: "The Path of the Heavens")
        openAnotherEntry()
        assertTheSwitchIsReadable(on: Self.pillarsOfKnowledge)
    }

    func testTheSwitchKeepsItsWidthAtTheLargestText() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        assertTheSwitchIsReadable(on: "The Path of the Heavens")
        openAnotherEntry()
        assertTheSwitchIsReadable(on: Self.pillarsOfKnowledge)
    }

    /// An entry that no link led to has only the system's Back, to the list.
    private func openAnotherEntry() {
        app.buttons["Search Everything"].firstMatch.tap()
        let field = app.searchFields["Search Everything"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        field.typeText(Self.pillarsOfKnowledge)
        let match = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", Self.pillarsOfKnowledge)).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 10), app.debugDescription)
        match.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.staticTexts[Self.pillarsOfKnowledge].firstMatch.waitForExistence(timeout: 30),
                      app.debugDescription)
        XCTAssertFalse(app.buttons["Back to Previous Entry"].exists, app.debugDescription)
    }

    private func assertTheSwitchIsReadable(on name: String, file: StaticString = #filePath, line: UInt = #line) {
        let lore = app.segmentedControls.buttons["Lore"]
        XCTAssertTrue(lore.waitForExistence(timeout: 60), app.debugDescription, file: file, line: line)
        // The bar may leave the name out, so VoiceOver must find it above the page.
        XCTAssertTrue(app.staticTexts[name].firstMatch.waitForExistence(timeout: 30), app.debugDescription,
                      file: file, line: line)
        keepScreenshot()
        // Squeezed, each side was 18 points wide.
        XCTAssertGreaterThan(lore.frame.width, 60, "The switch is too narrow for its words.", file: file, line: line)
        XCTAssertTrue(app.frame.contains(lore.frame), "The switch reaches off the screen.", file: file, line: line)
        lore.tap()
        let isChosen = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: lore)
        XCTAssertEqual(XCTWaiter().wait(for: [isChosen], timeout: 10), .completed, file: file, line: line)
    }

    private func keepScreenshot() {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Switch"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

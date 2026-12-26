import XCTest

/// A creature's page: its stat block, written like an item's, whose links open glossary popovers; its battle card,
/// full screen from a button; and its lore on a tab of its own.
final class BattleCardUITests: XCTestCase {
    private static let granitescale = "Compendium.pf2e.pathfinder-monster-core.Actor.MXSKccQqbQqQ77Ii"
    /// A creature with a battle card but no lore.
    private static let luckyLanks = "Compendium.pf2e.outlaws-of-alkenstar-bestiary.Actor.eBM6yUAHDyEp8Ewi"
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func testPageShowsTheStatBlock() {
        launch(Self.granitescale)
        XCTAssertTrue(statBlock.waitForExistence(timeout: 60), app.debugDescription)
        // It shows for a few seconds as the page opens (#271), which a slow Mac may not catch, then after a tap.
        XCTAssertTrue(app.buttons["battle-card"].waitForNonExistence(timeout: 30), "The button stays without a tap")
        // Voice Control's "Tap Battle Card" still finds it.
        XCTAssertTrue(app.buttons["battle-card-hidden"].exists, app.debugDescription)
        showBattleCardButton()
    }

    func testTraitOpensItsGlossaryEntry() {
        launch(Self.granitescale)
        let humanoid = app.webViews.links.matching(NSPredicate(format: "label ==[c] %@", "humanoid")).firstMatch
        XCTAssertTrue(humanoid.waitForExistence(timeout: 15), app.debugDescription)
        humanoid.tap()
        // The popover's own page, which can take a while to draw.
        XCTAssertTrue(text(containing: "reason and act much like humans").waitForExistence(timeout: 60),
                      app.debugDescription)
    }

    func testButtonShowsTheBattleCardFullScreen() {
        launch(Self.granitescale)
        let battleCard = showBattleCardButton()
        battleCard.tap()
        // The card's trait opens its glossary entry: the card took the glossary to where it opened.
        let humanoid = app.buttons.matching(NSPredicate(format: "label ==[c] %@", "humanoid")).firstMatch
        XCTAssertTrue(humanoid.waitForExistence(timeout: 15), app.debugDescription)
        humanoid.tap()
        XCTAssertTrue(text(containing: "reason and act much like humans").waitForExistence(timeout: 30),
                      app.debugDescription)
        // Below the entry, as a person would: a tap in an iPhone's top corner, beside the clock, doesn't close it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.93)).tap()
        XCTAssertTrue(text(containing: "reason and act much like humans").waitForNonExistence(timeout: 10),
                      app.debugDescription)
        // Full screen opens with its icons hidden; a tap shows the one that closes it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["Exit Full Screen"].waitForExistence(timeout: 5), app.debugDescription)
        keepPicture(named: "Card without art")
        XCTAssertFalse(app.buttons["Flip Card"].exists, "Without art, the card has no back to flip to (#47).")
        app.buttons["Exit Full Screen"].tap()
        XCTAssertTrue(app.buttons["Exit Full Screen"].waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(battleCard.waitForExistence(timeout: 5), app.debugDescription)
    }

    func testCardWithArtFlips() throws {
        let art = FileManager.default.temporaryDirectory.appendingPathComponent("card-art.png")
        let square = CGRect(x: 0, y: 0, width: 200, height: 200)
        try UIGraphicsImageRenderer(bounds: square).pngData { context in
            UIColor.systemTeal.setFill()
            context.fill(square)
        }.write(to: art)
        app.launchEnvironment["FIELD_GUIDE_STORE_ART"] = art.path
        launch(Self.granitescale)
        showBattleCardButton().tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let flip = app.buttons["Flip Card"].firstMatch
        XCTAssertTrue(flip.waitForExistence(timeout: 10), app.debugDescription)
        flip.tap()
        XCTAssertTrue(app.buttons["Show Stat Block"].waitForExistence(timeout: 5), app.debugDescription)
        keepPicture(named: "Card with art, turned over")
    }

    /// Lore comes from the user's own sourcebooks, so a Simulator without them (a clean one, as in CI) skips this.
    func testLoreTabShowsTheLoreWithoutTheStatBlock() throws {
        launch(Self.granitescale, view: "lore")
        try XCTSkipUnless(app.segmentedControls.buttons["Stats"].waitForExistence(timeout: 15),
                          "The granitescale has no lore here: add a sourcebook with it to run this.")
        let lore = app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "shed scales"))
        XCTAssertTrue(lore.firstMatch.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertFalse(statBlock.exists)
        XCTAssertTrue(app.segmentedControls.buttons["Stats"].exists)
    }

    func testCreatureWithoutLoreShowsOnlyItsStats() {
        launch(Self.luckyLanks, view: "lore")
        XCTAssertTrue(statBlock.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertFalse(app.segmentedControls.buttons["Lore"].exists)
        showBattleCardButton()
    }

    /// Keeps a picture of the card for a look by eye, once its turn and its icons' fade are over.
    private func keepPicture(named name: String) {
        _ = XCTWaiter.wait(for: [XCTestExpectation()], timeout: 1)
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func launch(_ entry: String, view: String = "card") {
        app.launchEnvironment["FIELD_GUIDE_SELECT"] = entry
        app.launchArguments = ["-creatureView", view]
        app.launch()
    }

    /// The battle card button, which shows after a tap on the page (here on its Perception line, which isn't a link).
    @discardableResult
    private func showBattleCardButton() -> XCUIElement {
        XCTAssertTrue(statBlock.waitForExistence(timeout: 60), app.debugDescription)
        statBlock.tap()
        let battleCard = app.buttons["battle-card"]
        XCTAssertTrue(battleCard.waitForExistence(timeout: 15), app.debugDescription)
        return battleCard
    }

    /// The stat block's Perception line, on the page.
    private var statBlock: XCUIElement {
        app.webViews.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Perception")).firstMatch
    }

    private func text(containing fragment: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", fragment)).firstMatch
    }
}

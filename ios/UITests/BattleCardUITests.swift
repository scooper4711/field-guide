import XCTest

/// A creature's page: its stat block, written like an item's, whose links open glossary popovers; its battle card,
/// full screen from a button; and its lore on a tab of its own.
final class BattleCardUITests: XCTestCase {
    private static let granitescale = "Compendium.pf2e.pathfinder-monster-core.Actor.MXSKccQqbQqQ77Ii"
    /// The Goblin Warrior, which the sample sourcebook has lore for.
    private static let goblinWarrior = "Compendium.pf2e.pathfinder-monster-core.Actor.fLLKuOXwPq1Iq0U4"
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
        XCTAssertFalse(app.buttons["battle-card"].exists, "The button shows only after a tap")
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
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.05)).tap()
        // Full screen opens with its icons hidden; a tap shows the one that closes it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["Exit Full Screen"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["Exit Full Screen"].tap()
        XCTAssertTrue(battleCard.waitForExistence(timeout: 5), app.debugDescription)
    }

    /// Lore comes from the user's own sourcebooks; a simulator has none, so the app reads the sample.
    func testLoreTabShowsTheLoreWithoutTheStatBlock() {
        SampleSourcebook.add(to: app)
        launch(Self.goblinWarrior, view: "lore")
        let lore = app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", SampleSourcebook.marker))
        XCTAssertTrue(lore.firstMatch.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertFalse(statBlock.exists)
        XCTAssertTrue(app.segmentedControls.buttons["Stats"].exists)
    }

    func testCreatureWithoutLoreShowsOnlyItsStats() {
        launch(Self.luckyLanks, view: "lore")
        XCTAssertTrue(statBlock.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertFalse(app.segmentedControls.buttons["Lore"].exists)
        showBattleCardButton()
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

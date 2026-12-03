import XCTest

/// The App Store's screenshots, made by `scripts/store-screenshots.sh`: the categories, one stat block in Painted, in
/// Flat and in Starfinder's Painted, item and spell pages, Valeros's card art, and a search with filters.
/// `SCREENSHOT_DIR` is where they go; `STORE_ART` is Valeros's Community Use art, and the script puts his custom
/// creature in the simulator's shared library first.
final class StoreScreenshots: XCTestCase {
    private static let wyvern = "Compendium.pf2e.pathfinder-monster-core.Actor.5iqkL9Me5164H7NY"
    private static let dragon = "Compendium.sf2e.alien-core-bestiary.Actor.5vXec1yLAA0L44im"
    private static let staff = "Compendium.pf2e.equipment-srd.Item.opfpl1JmKgrfds9P"
    private static let stinkingCloud = "Compendium.pf2e.spells-srd.Item.GKpEcy9WId6NJvtx"
    private static let laserPistol = "Compendium.sf2e.equipment.Item.qIgcUV22LaDCzmb2"
    /// The custom creature the script adds: `scripts/store/valeros.json`.
    private static let bowOfSunSlaying = "Compendium.pf2e.equipment-srd.Item.fqOcjvpOdIIAx0k5"
    private static let valeros = "custom.5A1E0505-0000-4000-8000-000000000003"

    private var folder: URL!

    override func setUpWithError() throws {
        let environment = ProcessInfo.processInfo.environment
        let path = environment["SCREENSHOT_DIR"] ?? ""
        try XCTSkipIf(path.isEmpty, "Run scripts/store-screenshots.sh to make the store screenshots.")
        folder = URL(fileURLWithPath: path)
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func testTour() throws {
        try save("1-categories", launch())
        try save("2-stat-block-painted", launch(Self.wyvern, category: "bestiary"))
        try save("3-stat-block-flat", launch(Self.wyvern, style: "flat", category: "bestiary"))
        try save("4-stat-block-starfinder", launch(Self.dragon, system: "sf2e", category: "bestiary"))
        try save("5-item-flat", launch(Self.staff, style: "flat", category: "equipment"))
        try save("6-spell-popover", spellWithPopover())
        try save("7-item-starfinder", launch(Self.laserPistol, system: "sf2e", category: "equipment"))
        try save("8-valeros-art", valerosArt())
        try save("9-search-and-filters", searchWithFilters())
    }

    private func spellWithPopover() throws -> XCUIApplication {
        let app = try launch(Self.stinkingCloud, category: "spells")
        let link = app.webViews.links["Sickened 1"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 60), app.debugDescription)
        link.tap()
        XCTAssertTrue(app.buttons["Open"].firstMatch.waitForExistence(timeout: 60), app.debugDescription)
        // The popover's page, not just its spinner.
        let condition = app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "You feel ill"))
        XCTAssertTrue(condition.firstMatch.waitForExistence(timeout: 60), app.debugDescription)
        return app
    }

    private func valerosArt() throws -> XCUIApplication {
        let app = try launch(Self.valeros, category: "bestiary")
        let hitPoints = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "HP 47")).firstMatch
        XCTAssertTrue(hitPoints.waitForExistence(timeout: 60), app.debugDescription)
        hitPoints.tap()
        let flip = app.buttons["Flip Card"]
        XCTAssertTrue(flip.waitForExistence(timeout: 60), app.debugDescription)
        flip.tap()
        return app
    }

    /// On an iPad, the filters' popover over a search; on an iPhone, whose search bar covers the list's toolbar and
    /// whose filters cover the list, the search's results after the filters are chosen.
    private func searchWithFilters() throws -> XCUIApplication {
        let isPhone = UIDevice.current.userInterfaceIdiom == .phone
        // An iPad shows a page beside the list; an iPhone opens the list from the categories.
        let app = try launch(isPhone ? nil : Self.bowOfSunSlaying, category: "equipment")
        let equipment = app.buttons["Equipment"].firstMatch
        if isPhone, equipment.waitForExistence(timeout: 3), equipment.isHittable { equipment.tap() }
        if isPhone {
            try chooseMagical(in: app)
            app.buttons["Done"].firstMatch.tap()
            try search(in: app)
        } else {
            try search(in: app)
            try chooseMagical(in: app)
            hideKeyboard(in: app)
        }
        return app
    }

    /// An iPad keyboard's own key that puts it away, so the popover shows whole.
    private func hideKeyboard(in app: XCUIApplication) {
        let labels = ["Hide keyboard", "Dismiss keyboard"]
        let hide = app.keyboards.buttons.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
        if hide.exists { hide.tap() }
        dismissKeyboardTip(in: app)
    }

    /// The system's one-time "Quickly Change Keyboards" tip, which a fresh simulator shows over the app.
    private func dismissKeyboardTip(in app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for owner in [app, springboard] {
            let carryOn = owner.buttons["Continue"].firstMatch
            if carryOn.waitForExistence(timeout: 2) { carryOn.tap() }
        }
    }

    private func search(in app: XCUIApplication) throws {
        // The list's own search, not the sidebar's Search Everything.
        let search = app.searchFields["Search names"].firstMatch
        // The iPhone Duo's toolbar, down the side, shows search as a button until it is tapped.
        let searchButton = app.buttons["Search"].firstMatch
        if !search.waitForExistence(timeout: 5), searchButton.exists { searchButton.tap() }
        XCTAssertTrue(search.waitForExistence(timeout: 60), app.debugDescription)
        search.tap()
        search.typeText("bow\n")
    }

    private func chooseMagical(in app: XCUIApplication) throws {
        let filters = app.buttons["Filters"].firstMatch
        XCTAssertTrue(filters.waitForExistence(timeout: 60), app.debugDescription)
        filters.tap()
        let field = app.textFields["Traits Field"]
        XCTAssertTrue(field.waitForExistence(timeout: 60), app.debugDescription)
        // A sheet still sliding up takes the tap without giving the field focus.
        Thread.sleep(forTimeInterval: 1.5)
        field.tap()
        if !field.hasKeyboardFocus { field.tap() }
        field.typeText("magi")
        let magical = app.buttons["Magical"].firstMatch
        XCTAssertTrue(magical.waitForExistence(timeout: 60), app.debugDescription)
        magical.tap()
    }

    /// The app at `entry` in `category`, so an iPad's list matches the page, or at its categories, once the sourcebook
    /// check has gone.
    private func launch(_ entry: String? = nil, system: String = "pf2e", style: String = "painted",
                        category: String? = nil) throws -> XCUIApplication {
        let app = XCUIApplication()
        let environment = ProcessInfo.processInfo.environment
        if let entry { app.launchEnvironment["FIELD_GUIDE_SELECT"] = entry }
        app.launchEnvironment["FIELD_GUIDE_STORE_ART"] = environment["STORE_ART"] ?? ""
        app.launchArguments = ["-creatureView", "card", "-system", system, "-style", style]
            + (category.map { ["-category", $0] } ?? [])
        app.launch()
        let status = app.staticTexts["Looking for new sourcebooks…"]
        XCTAssertTrue(status.waitForNonExistence(timeout: 90), "The sourcebook check is still on screen")
        return app
    }

    private func save(_ name: String, _ app: XCUIApplication) throws {
        Thread.sleep(forTimeInterval: 3)
        let file = folder.appendingPathComponent("\(name).png")
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: file)
        app.terminate()
    }
}

private extension XCUIElement {
    var hasKeyboardFocus: Bool { (value(forKey: "hasKeyboardFocus") as? Bool) ?? false }
}

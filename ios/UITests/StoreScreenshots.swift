import XCTest

/// The App Store's screenshots, made by `scripts/store-screenshots.sh`: the categories, one stat block in Painted, in
/// Flat and in Starfinder's Painted, item and spell pages, Valeros's page with his art, and the filters. A phone's
/// popover is a condition's over the wyvern's full-screen battle card, and its filters are the sheet itself.
/// `SCREENSHOT_DIR` is where they go; `STORE_ART` is Valeros's Community Use art, and the script puts his custom
/// creature in the simulator's shared library first.
final class StoreScreenshots: XCTestCase {
    private static let wyvern = "Compendium.pf2e.pathfinder-monster-core.Actor.5iqkL9Me5164H7NY"
    private static let dragon = "Compendium.sf2e.alien-core-bestiary.Actor.5vXec1yLAA0L44im"
    private static let staff = "Compendium.pf2e.equipment-srd.Item.opfpl1JmKgrfds9P"
    private static let fireball = "Compendium.pf2e.spells-srd.Item.sxQZ6yqTn0czJxVd"
    private static let stinkingCloud = "Compendium.pf2e.spells-srd.Item.GKpEcy9WId6NJvtx"
    private static let laserPistol = "Compendium.sf2e.equipment.Item.qIgcUV22LaDCzmb2"
    /// The custom creature the script adds: `scripts/store/valeros.json`.
    private static let bowOfSunSlaying = "Compendium.pf2e.equipment-srd.Item.fqOcjvpOdIIAx0k5"
    private static let valeros = "custom.5A1E0505-0000-4000-8000-000000000003"

    /// A phone shows a link's page and the filters as sheets, which cover the page and the list.
    @MainActor private static var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    private var folder: URL!

    override func setUpWithError() throws {
        let environment = ProcessInfo.processInfo.environment
        let path = environment["SCREENSHOT_DIR"] ?? ""
        try XCTSkipIf(path.isEmpty, "Run scripts/store-screenshots.sh to make the store screenshots.")
        folder = URL(fileURLWithPath: path)
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    @MainActor func testTour() throws {
        // An iPad shows the categories beside a spell, not beside an empty page.
        try save("1-categories", Self.isPhone ? launch() : launch(Self.fireball, category: "spells"))
        try save("2-stat-block-painted", withoutSidebar(launch(Self.wyvern, category: "bestiary")))
        try save("3-stat-block-flat", withoutSidebar(launch(Self.wyvern, style: "flat", category: "bestiary")))
        try save("4-stat-block-starfinder", withoutSidebar(launch(Self.dragon, system: "sf2e", category: "bestiary")))
        try save("5-item-flat", launch(Self.staff, style: "flat", category: "equipment"))
        if Self.isPhone {
            try save("6-trait-popover", traitWithPopover())
        } else {
            try save("6-spell-popover", spellWithPopover())
        }
        try save("7-item-starfinder", launch(Self.laserPistol, system: "sf2e", category: "equipment"))
        try save("8-valeros-page", valerosPage())
        if Self.isPhone {
            try save("9-filters", filters())
        } else {
            try save("9-search-and-filters", searchWithFilters())
        }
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

    /// A phone's popover: the wyvern's battle card full screen, with a linked condition's glossary entry over its
    /// middle, so the creature's name stays in sight. A link on the page would open as a sheet, which hides the page,
    /// and the card shows nowhere else.
    private func traitWithPopover() throws -> XCUIApplication {
        let app = try launch(Self.wyvern, category: "bestiary")
        // The button shows after a tap on the page, here on its Perception line, which isn't a link.
        let perception = app.webViews.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Perception"))
        XCTAssertTrue(perception.firstMatch.waitForExistence(timeout: 60), app.debugDescription)
        perception.firstMatch.tap()
        let battleCard = app.buttons["Battle Card"]
        XCTAssertTrue(battleCard.waitForExistence(timeout: 15), app.debugDescription)
        battleCard.tap()
        // The card's own link: the page's, behind the card, stays in the tree on some phones.
        let onCard = NSPredicate(format: "label ==[c] %@ AND identifier BEGINSWITH %@", "Grabbed", "tabletop-glossary:")
        let link = app.links.matching(onCard).firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 60), app.debugDescription)
        let entry = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "held in place")).firstMatch
        link.tap()
        if !entry.waitForExistence(timeout: 10) {
            // The iPhone Duo reports a linked word in the card's text about two thirds of its width right of where
            // it draws it, so the tap above lands beside it (a finger on the word works) and shows the card's icons.
            // The same tap again hides them; then tap where the word is drawn.
            link.tap()
            link.coordinate(withNormalizedOffset: CGVector(dx: -0.4, dy: 0.5)).tap()
        }
        XCTAssertTrue(entry.waitForExistence(timeout: 60), app.debugDescription)
        return app
    }

    /// A phone's filters sheet over the spells: two traditions, a multiple choice, and a trait.
    private func filters() throws -> XCUIApplication {
        let app = try launch(category: "spells")
        let spells = app.buttons["Spells"].firstMatch
        if spells.waitForExistence(timeout: 3), spells.isHittable { spells.tap() }
        try chooseTrait("fire", "Fire", in: app)
        // Return puts the keyboard away, so the sheet shows whole.
        app.textFields["Traits Field"].typeText("\n")
        for tradition in ["Arcane", "Primal"] {
            let pill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", tradition)).firstMatch
            XCTAssertTrue(pill.waitForExistence(timeout: 60), app.debugDescription)
            pill.tap()
        }
        let any = app.buttons["Any of These"].firstMatch
        XCTAssertTrue(any.waitForExistence(timeout: 60), app.debugDescription)
        any.tap()
        return app
    }

    /// Valeros's page, written from his stat block, with his art in its header.
    @MainActor private func valerosPage() throws -> XCUIApplication {
        let app = try launch(Self.valeros, category: "bestiary")
        if !Self.isPhone {
            // Custom creatures after Ō sort to the end of the list (#150); a search shows him on his own.
            try search("Valeros", in: app)
            hideKeyboard(in: app)
        }
        let statBlock = app.webViews.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Perception"))
        XCTAssertTrue(statBlock.firstMatch.waitForExistence(timeout: 60), app.debugDescription)
        return app
    }

    /// An iPad's filters popover over a search, beside a page.
    @MainActor private func searchWithFilters() throws -> XCUIApplication {
        let app = try withoutSidebar(launch(Self.bowOfSunSlaying, category: "equipment"))
        try search("bow", in: app)
        try chooseTrait("magi", "Magical", in: app)
        hideKeyboard(in: app)
        return app
    }

    /// An iPad's list and page without the categories beside them.
    @MainActor private func withoutSidebar(_ app: XCUIApplication) throws -> XCUIApplication {
        guard !Self.isPhone else { return app }
        let toggle = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label CONTAINS[c] %@",
                                                      "ToggleSidebar", "Sidebar")).firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 60), app.debugDescription)
        toggle.tap()
        return app
    }

    /// An iPad keyboard's own key that puts it away, so the popover shows whole.
    private func hideKeyboard(in app: XCUIApplication) {
        let labels = ["Hide keyboard", "Dismiss keyboard"]
        let hide = app.keyboards.buttons.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
        // The keyboard may put itself away between the check and the tap.
        if hide.exists, hide.isHittable { hide.tap() }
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

    private func search(_ text: String, in app: XCUIApplication) throws {
        // The list's own search, not the sidebar's Search Everything.
        let search = app.searchFields["Search names"].firstMatch
        // The iPhone Duo's toolbar, down the side, shows search as a button until it is tapped.
        let searchButton = app.buttons["Search"].firstMatch
        if !search.waitForExistence(timeout: 5), searchButton.exists { searchButton.tap() }
        XCTAssertTrue(search.waitForExistence(timeout: 60), app.debugDescription)
        search.tap()
        search.typeText(text + "\n")
    }

    private func chooseTrait(_ typed: String, _ trait: String, in app: XCUIApplication) throws {
        let filters = app.buttons["Filters"].firstMatch
        XCTAssertTrue(filters.waitForExistence(timeout: 60), app.debugDescription)
        filters.tap()
        let field = app.textFields["Traits Field"]
        XCTAssertTrue(field.waitForExistence(timeout: 60), app.debugDescription)
        // A sheet still sliding up takes the tap without giving the field focus.
        Thread.sleep(forTimeInterval: 1.5)
        field.tap()
        if !field.hasKeyboardFocus { field.tap() }
        field.typeText(typed)
        let suggestion = app.buttons[trait].firstMatch
        XCTAssertTrue(suggestion.waitForExistence(timeout: 60), app.debugDescription)
        suggestion.tap()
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

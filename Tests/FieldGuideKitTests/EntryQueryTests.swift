import Testing
@testable import FieldGuideKit

func summary(_ name: String, level: Int? = 1, facets: [Facet: [String]] = [:]) -> EntrySummary {
    EntrySummary(id: "id.\(name)", system: .pathfinder, category: .spells, name: name, level: level,
                 subtitle: "Spell", image: "", facets: facets)
}

@Suite struct EntryQueryTests {
    let entries = [
        summary("Fireball", level: 3, facets: [.traits: ["Fire", "Manipulate"], .rarity: ["Common"]]),
        summary("Élan Vital", level: 5, facets: [.traits: ["Healing"], .rarity: ["Uncommon"]]),
        summary("Light", level: 1, facets: [.traits: ["Light", "Manipulate"], .rarity: ["Common"]]),
        summary("Rest", level: nil)
    ]

    @Test func matchesEveryWordOfTheNameIgnoringCaseAndAccents() {
        var query = EntryQuery(text: "elan")
        #expect(query.apply(to: entries).map(\.name) == ["Élan Vital"])
        query.text = "fire BALL"
        #expect(query.apply(to: entries).map(\.name) == ["Fireball"])
        query.text = ""
        #expect(query.apply(to: entries).count == 4 && !query.isFiltered)
    }

    @Test func searchingTextUsesTheCatalogsMatches() {
        let query = EntryQuery(text: "burst", searchesText: true)
        #expect(query.apply(to: entries, textMatches: ["id.Light"]).map(\.name) == ["Light"])
        #expect(EntryQuery(text: "", searchesText: true).apply(to: entries, textMatches: []).count == 4)
    }

    @Test func keepsLevelsInRangeAndDropsEntriesWithoutALevel() {
        var query = EntryQuery()
        query.minimumLevel = 2
        #expect(query.apply(to: entries).map(\.name) == ["Fireball", "Élan Vital"])
        query.maximumLevel = 4
        #expect(query.apply(to: entries).map(\.name) == ["Fireball"] && query.isFiltered)
    }

    @Test func traitsMustAllMatchWhileOtherFacetsNeedOne() {
        var query = EntryQuery()
        query.chosen[.traits] = ["Manipulate", "Fire"]
        #expect(query.apply(to: entries).map(\.name) == ["Fireball"])
        query.chosen = [.rarity: ["Common", "Uncommon"]]
        #expect(query.apply(to: entries).count == 3)
        query.chosen = [.rarity: []]
        #expect(query.apply(to: entries).count == 4)
    }

    @Test("Traits can match any chosen one, tradition all; a facet with one value per entry can't require all")
    func allOrAny() {
        var query = EntryQuery()
        query.chosen[.traits] = ["Healing", "Fire"]
        #expect(query.apply(to: entries).isEmpty)
        query.requiresAll[.traits] = false
        #expect(query.apply(to: entries).map(\.name) == ["Fireball", "Élan Vital"])
        let spells = [summary("Heal", facets: [.tradition: ["Divine", "Primal"]]),
                      summary("Bless", facets: [.tradition: ["Divine"]])]
        query = EntryQuery()
        query.chosen[.tradition] = ["Divine", "Primal"]
        #expect(query.apply(to: spells).count == 2 && !query.requiresAll(.tradition))
        query.requiresAll[.tradition] = true
        #expect(query.apply(to: spells).map(\.name) == ["Heal"])
        query.requiresAll[.rarity] = true
        query.chosen = [.rarity: ["Common", "Uncommon"]]
        #expect(!query.requiresAll(.rarity) && query.apply(to: entries).count == 3)
    }

    @Test("A deity is found under each of its values; All of These asks for both attributes")
    func deities() {
        let deities = [
            summary("Either", facets: [.sanctification: ["Holy", "Unholy"], .divineAttribute: ["Wisdom", "Strength"],
                                       .favoredWeapon: ["Dagger", "Staff"]]),
            summary("Unholy", facets: [.sanctification: ["Unholy"], .divineAttribute: ["Wisdom", "Charisma"],
                                       .favoredWeapon: ["Whip"]]),
            summary("Philosophy", facets: [.sanctification: ["None"]])
        ]
        func found(_ facet: Facet, _ values: Set<String>, all: Bool? = nil) -> [String] {
            var query = EntryQuery()
            query.chosen[facet] = values
            query.requiresAll[facet] = all
            return query.apply(to: deities).map(\.name)
        }
        #expect(found(.sanctification, ["Holy"]) == ["Either"])
        #expect(found(.sanctification, ["Unholy"]) == ["Either", "Unholy"])
        #expect(found(.sanctification, ["None"]) == ["Philosophy"])
        #expect(found(.favoredWeapon, ["Staff", "Whip"]) == ["Either", "Unholy"])
        #expect(found(.divineAttribute, ["Wisdom", "Strength"]) == ["Either", "Unholy"])
        #expect(found(.divineAttribute, ["Wisdom", "Strength"], all: true) == ["Either"])
    }

    @Test func sortsByLevelThenNameWithUnleveledLast() {
        var query = EntryQuery()
        query.sort = .level
        let more = entries + [summary("Acid Splash", level: 1)]
        #expect(query.apply(to: more).map(\.name) == ["Acid Splash", "Light", "Fireball", "Élan Vital", "Rest"])
    }
}

@Suite struct FacetOptionsTests {
    @Test func countsValuesAndOrdersThemTheGamesWay() {
        let entries = [
            summary("A", level: 2, facets: [.rarity: ["Rare"], .rank: ["10", "2"]]),
            summary("B", level: 7, facets: [.rarity: ["Common"], .rank: ["Cantrip"]]),
            summary("C", level: nil, facets: [.rarity: ["Common"], .source: ["Player Core 2", "Player Core"]])
        ]
        let options = FacetOptions(entries: entries, facets: [.rarity, .rank, .source])
        #expect(options.values(of: .rarity) == ["Common", "Rare"])
        #expect(options.values(of: .rank) == ["Cantrip", "2", "10"])
        #expect(options.values(of: .source) == ["Player Core", "Player Core 2"])
        #expect(options.count(of: "Common", in: .rarity) == 2 && options.count(of: "Unique", in: .rarity) == 0)
        #expect(FacetOptions.levelRange(of: entries) == 2...7)
        #expect(FacetOptions.levelRange(of: []) == nil)
    }

    @Test func sizesAndActionsFollowTheirOrder() {
        #expect(Facet.divineAttribute.sorted(["Charisma", "Wisdom", "Strength"]) == ["Strength", "Wisdom", "Charisma"])
        #expect(Facet.sanctification.sorted(["None", "Unholy", "Holy"]) == ["Holy", "Unholy", "None"])
        #expect(Facet.size.sorted(["Large", "Tiny", "Odd", "Medium"]) == ["Tiny", "Medium", "Large", "Odd"])
        #expect(Facet.actionType.sorted(["Passive", "Reaction", "One Action"]) == ["One Action", "Reaction", "Passive"])
    }
}

@Suite struct CategoryTests {
    @Test func everyCategoryHasATitleSymbolAndSingular() {
        for category in EntryCategory.allCases {
            #expect(!category.title.isEmpty && !category.symbol.isEmpty && !category.singularTitle.isEmpty)
        }
        #expect(EntryCategory.campaignFeatures.title == "Campaign Features")
        #expect(EntryCategory.deities.singularTitle == "Deity" && EntryCategory.spells.singularTitle == "Spell")
        #expect(EntryCategory.bestiary.singularTitle == "Creature"
            && EntryCategory.ancestries.singularTitle == "Ancestry")
        #expect(EntryCategory.classes.singularTitle == "Class")
    }

    @Test func categoriesKnowTheirFiltersAndLevels() {
        #expect(EntryCategory.spells.facets == [.rank, .spellKind, .tradition, .castingTime])
        #expect(EntryCategory.actions.facets == [.actionType] && !EntryCategory.actions.hasLevels)
        #expect(EntryCategory.bestiary.facets == [.size] && EntryCategory.bestiary.hasLevels)
        #expect(EntryCategory.feats.facets == [.featCategory]
            && EntryCategory.campaignFeatures.facets == [.featCategory])
        #expect(EntryCategory.equipment.facets == [.itemType] && EntryCategory.hazards.facets == [.complexity])
        #expect(EntryCategory.deities.facets == [.sanctification, .divineAttribute, .divineSkill, .favoredWeapon])
        #expect(EntryCategory.gmScreen.facets == [.section])
        #expect(EntryCategory.gmScreen.title == "GM Screen" && EntryCategory.gmScreen.singularTitle == "GM Screen")
        #expect(!EntryCategory.gmScreen.hasLevels)
        #expect(EntryCategory.organizedPlay.title == "Organized Play")
        #expect(EntryCategory.organizedPlay.symbol == "person.3")
        #expect(EntryCategory.organizedPlay.singularTitle == "Organized Play" && !EntryCategory.organizedPlay.hasLevels)
        #expect(EntryCategory.organizedPlay.facets == [.section])
        #expect(Facet.allCases.allSatisfy { !$0.title.isEmpty })
        #expect(Facet.traits.requiresAllAtFirst && !Facet.rarity.offersAllOrAny)
        #expect(Facet.allCases.filter(\.offersAllOrAny) == [.traits, .tradition, .divineAttribute])
        #expect(GameSystem.pathfinder.title == "Pathfinder" && GameSystem.starfinder.title == "Starfinder")
    }
}

@Suite struct EntryGroupTests {
    func entry(_ name: String, section: String?) -> EntrySummary {
        EntrySummary(id: name, system: .pathfinder, category: .organizedPlay, name: name, level: nil, subtitle: "",
                     image: "", facets: section.map { [.section: [$0]] } ?? [:])
    }

    @Test("Entries group by section, in the order the sections first come, keeping the entries' order")
    func bySection() {
        let entries = [entry("b", section: "Core"), entry("a", section: "Intro"), entry("c", section: "Core"),
                       entry("d", section: nil)]
        let groups = EntryGroup.bySection(entries)
        #expect(groups.map(\.title) == ["Core", "Intro", ""])
        #expect(groups.map { $0.entries.map(\.name) } == [["b", "c"], ["a"], ["d"]])
        #expect(groups.first?.id == "Core" && EntryGroup.bySection([]).isEmpty)
        #expect(EntryCategory.organizedPlay.sectionOrder == .catalog && EntryCategory.spells.sectionOrder == nil)
    }

    @Test("The GM Screen's sections come by title, the entries without one last")
    func bySectionTitle() {
        let entries = [entry("d", section: nil), entry("b", section: "Running"), entry("a", section: "Playing"),
                       entry("c", section: "Running")]
        let groups = EntryGroup.bySection(entries, order: .title)
        #expect(groups.map(\.title) == ["Playing", "Running", ""])
        #expect(groups.map { $0.entries.map(\.name) } == [["a"], ["b", "c"], ["d"]])
        #expect(EntryCategory.gmScreen.sectionOrder == .title)
    }
}

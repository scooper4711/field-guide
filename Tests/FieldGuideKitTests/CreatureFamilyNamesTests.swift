import Bestiary
import FieldGuideKit
import Testing

@Suite("A creature's family, for its icon") struct CreatureFamilyNamesTests {
    @Test("The names go from narrow to broad", arguments: [
        (["giant", "troll"], ["troll", "humanoid"]), (["dragon", "fire"], ["dragon"]),
        (["undead", "dragon"], ["undead"]), (["fire"], []), ([], [])
    ])
    func names(traits: [String], names: [String]) {
        #expect(CreatureFamily.names(forTraits: traits) == names)
    }

    @Test("A name a later version stores gives way to the broader one; without any there is no family")
    func readsTheFirstKnownName() {
        #expect(Self.entry(["bugbear", "humanoid"]).creatureFamily == .humanoid)
        #expect(Self.entry(["bugbear"]).creatureFamily == nil)
        #expect(Self.entry([]).creatureFamily == nil)
    }

    @Test("It is never offered as a filter", arguments: EntryCategory.allCases)
    func isNoFilter(category: EntryCategory) {
        #expect(!category.facets.contains(.creatureFamily))
    }

    private static func entry(_ names: [String]) -> EntrySummary {
        EntrySummary(id: "a", system: .pathfinder, category: .bestiary, name: "A", level: 1, subtitle: "", image: "",
                     facets: [.creatureFamily: names])
    }
}

import Bestiary
import CreatureIcons
import FieldGuideKit
import Testing
@testable import FieldGuideUI

@Suite("The icon of an entry without a picture") struct StandInTests {
    @Test("A creature's goes by its family, also when it has none; a hazard keeps its category's")
    func choosesByFamily() {
        #expect(StandIn(for: Self.entry(.bestiary, ["troll", "humanoid"])) == .creature(.troll))
        #expect(StandIn(for: Self.entry(.bestiary, [])) == .creature(nil))
        #expect(StandIn(for: Self.entry(.hazards, [])) == .category(.hazards))
    }

    @Test("Every family has an icon, and so has a creature without one", arguments: CreatureFamily.allCases + [nil])
    func hasAnIcon(family: CreatureFamily?) {
        #expect(CreatureIcon.image(for: family) != nil)
    }

    private static func entry(_ category: EntryCategory, _ families: [String]) -> EntrySummary {
        EntrySummary(id: "a", system: .pathfinder, category: category, name: "A", level: 1, subtitle: "", image: "",
                     facets: [.creatureFamily: families])
    }
}

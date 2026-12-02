import FieldGuideKit
import SwiftUI
import Testing
@testable import FieldGuideUI

@Suite("Category icons")
@MainActor
struct CategoryIconTests {
    @Test("Organized Play shows the system's Society emblem; other categories a symbol")
    func emblems() {
        #expect(CategoryIcon.emblem(of: .organizedPlay, in: .pathfinder) == "organized-play-pf2e")
        #expect(CategoryIcon.emblem(of: .organizedPlay, in: .starfinder) == "organized-play-sf2e")
        #expect(CategoryIcon.emblem(of: .spells, in: .pathfinder) == nil)
    }

    #if os(macOS)
    @Test("Both emblems are in the app's resources and draw at the size of a symbol", arguments: GameSystem.allCases)
    func drawn(system: GameSystem) throws {
        let name = try #require(CategoryIcon.emblem(of: .organizedPlay, in: system))
        let image = try #require(Bundle.module.image(forResource: name))
        #expect(image.size.height == 20)
        let hosting = NSHostingView(rootView: CategoryIcon(category: .organizedPlay, system: system))
        #expect(hosting.fittingSize.height == 20)
    }
    #endif
}

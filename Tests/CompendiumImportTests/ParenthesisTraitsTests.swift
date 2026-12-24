import CreatureImport
import FieldGuideKit
import Foundation
import Testing
@testable import CompendiumImport

@Suite struct ParenthesisTraitsTests {
    static let actions = PackLocation(system: .pathfinder, folder: "actions", linkName: "actionspf2e",
                                      documentType: "Item", directory: URL(fileURLWithPath: "/"))

    static func action(_ id: String, _ name: String, traits: [String] = ["primal"]) -> SourceDocument {
        SourceDocument(pack: actions, json: .object([
            "_id": .string(id), "name": .string(name), "type": .string("action"),
            "system": .object(["traits": .object(["value": .array(traits.map(JSONValue.string))])])
        ]), category: .actions)
    }

    static func candidate(_ name: String, _ category: EntryCategory) -> ParenthesisTraits.LinkCandidate {
        .init(id: "\(category.rawValue).\(name)", system: .pathfinder, category: category, name: name)
    }

    @Test func theParenthesisMovesToTheEndAndBecomesATrait() {
        #expect(ParenthesisTraits.renaming("(Horned Dragon) Apex Dominance")
            == .init(name: "Apex Dominance (Horned Dragon)", traits: ["Horned Dragon"]))
        #expect(ParenthesisTraits.renaming("(Stargut Hydra) Skymetal Metamorphosis (Abysium)")?.name
            == "Skymetal Metamorphosis (Abysium) (Stargut Hydra)")
        #expect(ParenthesisTraits.renaming("(Vampire, Nosferatu Thrall) Drink Blood")?.traits
            == ["Vampire, Nosferatu Thrall"])
    }

    @Test func mythicLeavesTheNameAndAffinityAblazeGivesTwoTraits() {
        #expect(ParenthesisTraits.renaming("(Mythic) Mythic Weakness (Frailty)")
            == .init(name: "Mythic Weakness (Frailty)", traits: ["Mythic"]))
        #expect(ParenthesisTraits.renaming("(Affinity Ablaze) Arms of Balance: Walking the Cardinal Paths")
            == .init(name: "Walking the Cardinal Paths (Affinity Ablaze)",
                     traits: ["Affinity Ablaze", "Arms of Balance"]))
    }

    /// A creature's own copy of an action, in its stat block, takes the name the Actions list gives it (#192).
    @Test func aStatBlocksAbilityIsNamedAsItsAction() {
        let ability = { (name: String) in JSONValue.object(["name": .string(name), "type": .string("action")]) }
        #expect(CreatureAbilities.name(of: ability("(Lich) Drain Soul Cage")) == "Drain Soul Cage (Lich)")
        #expect(CreatureAbilities.name(of: ability("(Mythic) Remove a Condition")) == "Remove a Condition")
        #expect(CreatureAbilities.name(of: ability("Breath Weapon")) == "Breath Weapon")
    }

    /// What the name no longer says becomes a trait of the stat block's ability; what it still says doesn't (#192).
    @Test func aStatBlocksAbilityKeepsMythicAsATrait() {
        let ability = { (name: String, traits: [String]) in
            JSONValue.object(["name": .string(name), "type": .string("action"),
                              "system": .object(["traits": .object(["value": .array(traits.map(JSONValue.string))])])])
        }
        #expect(CreatureAbilities.traitLabels(of: ability("(Mythic) Remove a Condition", ["concentrate"]))
            == ["concentrate", "mythic"])
        #expect(CreatureAbilities.traitLabels(of: ability("(Mythic) Reroll", ["mythic"])) == ["mythic"])
        #expect(CreatureAbilities.traitLabels(of: ability("(Lich) Drain Soul Cage", ["arcane"])) == ["arcane"])
        #expect(CreatureAbilities.traitLabels(of: ability("Breath Weapon", [])).isEmpty)
    }

    @Test func otherNamesStayAsTheyAre() {
        #expect(ParenthesisTraits.renaming("Healing Potion (Greater)") == nil)
        #expect(ParenthesisTraits.renaming("(Empty)") == nil)
        #expect(ParenthesisTraits.renaming("() Nothing") == nil)
        #expect(ParenthesisTraits.renaming("(Unclosed Name") == nil)
    }

    @Test func slugsAreLowercaseWordsJoinedByHyphens() {
        #expect(ParenthesisTraits.slug(of: "Winter's Roar") == "winters-roar")
        #expect(ParenthesisTraits.slug(of: "Vampire, Jiang-Shi, Basic") == "vampire-jiang-shi-basic")
        #expect(ParenthesisTraits.slug(of: "Mythic") == "mythic")
    }

    @Test func renamedActionsGetTheTraitOnceAndKeepTheirFormerName() {
        let parentheses = ParenthesisTraits(documents: [
            Self.action("a1", "(Horned Dragon) Apex Dominance"), Self.action("a2", "(Zombie) Grab", traits: ["zombie"]),
            Self.action("a3", "Healing Touch")
        ])
        let documents = parentheses.documents
        #expect(documents.map(\.name) == ["Apex Dominance (Horned Dragon)", "Grab (Zombie)", "Healing Touch"])
        #expect(documents[0].systemData[path: "traits.value"].strings == ["primal", "horned-dragon"])
        #expect(documents[1].systemData[path: "traits.value"].strings == ["zombie"])
        #expect(parentheses.formerNames[documents[0].uuid] == "(Horned Dragon) Apex Dominance")
        #expect(parentheses.formerNames[documents[2].uuid] == nil)
    }

    @Test func onlyActionsAreRenamed() {
        var feat = Self.action("f1", "(Ghost) Haunt")
        feat.category = .feats
        #expect(ParenthesisTraits(documents: [feat]).documents[0].name == "(Ghost) Haunt")
    }

    @Test func aTraitLinksToTheOneCreatureArchetypeAncestryOrBackgroundOfItsName() {
        let parentheses = ParenthesisTraits(documents: [
            Self.action("a1", "(Graveknight) Ruinous Weapons"), Self.action("a2", "(Ghost) Haunt"),
            Self.action("a3", "(Dragon) Breath"), Self.action("a4", "(Halfling) Lucky")
        ])
        let candidates = [
            Self.candidate("Graveknight", .bestiary), Self.candidate("Ghost", .bestiary),
            Self.candidate("Ghost", .archetypes), Self.candidate("Dragon", .actions),
            Self.candidate("Halfling", .ancestries)
        ]
        let links = parentheses.entryLinks(among: candidates)
        let ids = parentheses.documents.map(\.uuid)
        #expect(links[ids[0]] == ["graveknight": "bestiary.Graveknight"])
        #expect(links[ids[1]] == nil, "two entries of that name")
        #expect(links[ids[2]] == nil, "an action of that name is a coincidence")
        #expect(links[ids[3]] == ["halfling": "ancestries.Halfling"])
    }

    @Test func aTraitWithItsOwnPageKeepsItUnlessTheTableChoseAnEntry() {
        let parentheses = ParenthesisTraits(documents: [
            Self.action("a1", "(Zombie) Grab"), Self.action("a2", "(Bulwark) Stand Firm")
        ])
        let candidates = [Self.candidate("Zombie", .archetypes), Self.candidate("Stone Bulwark", .bestiary)]
        let localizer = Localizer(roots: [.object(["PF2E": .object([
            "TraitDescriptionZombie": .string("Undead."), "TraitDescriptionBulwark": .string("Armor.")
        ])])])
        let links = parentheses.entryLinks(among: candidates,
                                           glossary: TraitGlossary(localizers: [.pathfinder: localizer]))
        let ids = parentheses.documents.map(\.uuid)
        #expect(links[ids[0]] == nil, "Zombie opens its trait page")
        #expect(links[ids[1]] == ["bulwark": "bestiary.Stone Bulwark"], "Stephen chose Stone Bulwark")
    }

    @Test func stephensTableChoosesTheEntryOrNone() {
        let parentheses = ParenthesisTraits(documents: [
            Self.action("a1", "(Horned Dragon) Apex Dominance"), Self.action("a2", "(Bulwark) Stand Firm"),
            Self.action("a3", "(Floodslain) Drown")
        ])
        let candidates = [
            Self.candidate("Horned Dragon (Adult)", .bestiary), Self.candidate("Stone Bulwark", .bestiary),
            Self.candidate("Floodslain", .bestiary)
        ]
        let links = parentheses.entryLinks(among: candidates)
        let ids = parentheses.documents.map(\.uuid)
        #expect(links[ids[0]] == ["horned-dragon": "bestiary.Horned Dragon (Adult)"])
        #expect(links[ids[1]] == ["bulwark": "bestiary.Stone Bulwark"])
        #expect(links[ids[2]] == nil)
    }

    @Test func theGlossaryLearnsNewTraitsWithoutBorrowingDescriptions() {
        let localizer = Localizer(roots: [.object(["PF2E": .object([
            "TraitSecret": .string("Secret"), "TraitDescriptionSecret": .string("Rolled in secret.")
        ])])])
        let parentheses = ParenthesisTraits(documents: [Self.action("a1", "(Secret Society) Hide"),
                                                        Self.action("a2", "(Secret) Whisper")])
        let glossary = parentheses.registered(in: TraitGlossary(localizers: [.pathfinder: localizer]))
        #expect(glossary.label(of: "secret-society", in: .pathfinder) == "Secret Society")
        #expect(glossary.description(of: "secret-society", in: .pathfinder) == nil)
        #expect(glossary.label(of: "secret", in: .pathfinder) == "Secret")
        #expect(glossary.description(of: "secret", in: .pathfinder) == "Rolled in secret.")
    }

    @Test func linksByTheFormerNameFindTheEntryAndShowItsNewName() {
        let parentheses = ParenthesisTraits(documents: [Self.action("a1", "(Ghost) Fetch")])
        var links = LinkIndex(documents: parentheses.documents)
        parentheses.register(in: &links)
        let id = parentheses.documents[0].uuid
        #expect(links.entryID(forLink: "Compendium.pf2e.actionspf2e.Item.(Ghost) Fetch") == id)
        #expect(links.entryID(forLink: "Compendium.pf2e.actionspf2e.Item.Fetch (Ghost)") == id)
        #expect(links.label("(Ghost) Fetch", of: id) == "Fetch (Ghost)")
        #expect(links.label("its fetch", of: id) == "its fetch")
        #expect(links.label(nil, of: id) == "Fetch (Ghost)")
    }

    @Test func aTraitWithAnEntryLinksToIt() {
        let traits = TraitsHTML(glossary: TraitGlossary(), system: .pathfinder)
        let html = traits.html(rarity: "common", traits: ["graveknight"], entries: ["graveknight": "bestiary.G"])
        #expect(html == "<div class=\"traits\"><a class=\"trait\" href=\"entry:bestiary.G\">Graveknight</a></div>")
    }
}

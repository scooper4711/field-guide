import Bestiary
@testable import FieldGuideUI
import Testing

@Suite("A custom creature's page")
struct CreaturePageHTMLTests {
    @Test("The header shows the creature's art, name and level")
    func header() {
        let html = page(fighter())
        #expect(html.contains("<header class=\"entry-header\"><img class=\"art\" "
            + "src=\"fieldguide:///images/creature/custom.F1\""))
        #expect(html.contains("<h1>Valeros</h1><p class=\"subtitle\">Creature 3</p>"))
    }

    @Test("A trait the catalog has links to its page; others are plain tags, after rarity and size")
    func traits() {
        var creature = fighter()
        creature.traits = TraitLine(rarity: "uncommon", size: "Medium", traits: ["human", "humanoid"])
        let html = page(creature) { $0 == "humanoid" ? "Humanoid" : nil }
        #expect(html.contains("<div class=\"traits\"><span class=\"trait rarity-uncommon\">Uncommon</span> "
            + "<span class=\"trait size\">Medium</span> <span class=\"trait\">Human</span> "
            + "<a class=\"trait\" href=\"trait:humanoid\">Humanoid</a></div>"))
    }

    @Test("The stat block's top lines, as Paizo prints them")
    func top() {
        let html = page(fighter())
        #expect(html.contains("<p><strong>Perception</strong> +7; darkvision</p>"))
        #expect(html.contains("<p><strong>Languages</strong> Common, Kelish</p>"))
        #expect(html.contains("<p><strong>Skills</strong> Athletics +11, Warfare Lore +6 (+8 vs. orcs)</p>"))
        #expect(html.contains("<p class=\"attributes\"><strong>Str</strong> +4, <strong>Dex</strong> +2, "
            + "<strong>Con</strong> +2, <strong>Int</strong> +1, <strong>Wis</strong> +0, <strong>Cha</strong> –1</p>"))
        #expect(html.contains("<p><strong>Items</strong> +1 longsword, steel shield</p>"))
    }

    @Test("Defenses, with details, hardness and resistances")
    func defenses() {
        var creature = fighter()
        var details = DefenseDetails()
        details.armorClass = "23 with shield raised"
        details.hardness = 5
        details.immunities = ["fire"]
        details.resistances = [DamageAdjustment(type: "physical", value: 3, exceptions: ["silver"])]
        creature.defenses = Defenses(armorClass: 21, fortitude: 9, reflex: 9, will: 7, hitPoints: 47, details: details)
        let html = page(creature)
        #expect(html.contains("<p><strong>AC</strong> 21 (23 with shield raised); <strong>Fort</strong> +9, "
            + "<strong>Ref</strong> +9, <strong>Will</strong> +7</p>"))
        #expect(html.contains("<p><strong>Hardness</strong> 5; <strong>HP</strong> 47; <strong>Immunities</strong> "
            + "fire; <strong>Resistances</strong> physical 3 (except silver)</p>"))
    }

    @Test("An AC note that brings its own parentheses gets no second pair")
    func armorClassNote() {
        var creature = fighter()
        var details = DefenseDetails()
        details.armorClass = "(22 with shed scales)"
        creature.defenses = Defenses(armorClass: 24, fortitude: 9, reflex: 9, will: 7, hitPoints: 47, details: details)
        #expect(page(creature).contains("<strong>AC</strong> 24 (22 with shed scales); <strong>Fort</strong>"))
    }

    @Test("Speed, Strikes and an ability with its glyph, traits and rules text")
    func offense() {
        let html = page(fighter())
        #expect(html.contains("<p><strong>Speed</strong> 20 feet, climb 10 feet</p>"))
        #expect(html.contains("<p class=\"strike\"><strong>Melee</strong> <span class=\"action-glyph\">"
            + "\(ActionIcons.character(for: .one))</span> +1 longsword +12 (versatile p), "
            + "<strong>Damage</strong> 1d8+4 slashing plus Grab</p>"))
        #expect(html.contains("<div class=\"ability\"><p class=\"ability-name\"><strong>Sweep</strong> "
            + "<span class=\"action-glyph\">\(ActionIcons.character(for: .two))</span> (flourish)</p>"
            + "<p><strong>Frequency</strong> 1/round</p><p>Each foe takes <em>1d6 slashing</em> damage, "
            + "DC 20 basic Reflex.</p><hr><p>Then it is <strong>off-guard</strong>.</p></div>"))
    }

    @Test("Abilities sit in their part of the stat block: interaction before defenses, defensive after")
    func abilityOrder() throws {
        let html = page(fighter())
        let bravery = try #require(html.range(of: "Bravery"))
        let aura = try #require(html.range(of: "Frightful Presence"))
        let armorClass = try #require(html.range(of: "<strong>AC</strong>"))
        #expect(aura.lowerBound < armorClass.lowerBound)
        #expect(armorClass.lowerBound < bravery.lowerBound)
    }

    @Test("Spellcasting lists the DC, attack and each rank")
    func spellcasting() {
        var creature = fighter()
        creature.spellcasting = [Spellcasting(name: "Arcane Innate Spells", difficultyClass: 20, attack: 12, ranks: [
            SpellRank(kind: .ranked, rank: 2, spells: [SpellEntry(name: "invisibility", note: "self only")]),
            SpellRank(kind: .cantrips, rank: 2, spells: [SpellEntry(name: "light")]),
            SpellRank(kind: .constant, rank: 1, spells: [SpellEntry(name: "detect magic")])
        ])]
        #expect(page(creature).contains("<p class=\"spellcasting\"><strong>Arcane Innate Spells</strong> DC 20, "
            + "attack +12; <strong>2nd</strong> invisibility (self only); <strong>Cantrips (2nd)</strong> light; "
            + "<strong>Constant (1st)</strong> detect magic</p>"))
    }

    @Test("A hazard shows Stealth, its description, Disable, Routine and Reset")
    func hazard() {
        var trap = Creature(key: "custom.H1", name: "Spinning Blades", game: .pathfinder)
        trap.kind = .hazard
        trap.level = 4
        var details = HazardDetails(stealth: 12, description: "Blades whirl out of the floor.")
        details.stealthDetails = "(trained)"
        details.disable = "DC 22 Thievery"
        details.routine = "{{actions:1}} The blades spin."
        details.reset = "One minute."
        trap.hazard = details
        let html = page(trap)
        #expect(html.contains("<p class=\"subtitle\">Hazard 4</p>"))
        #expect(html.contains("<section class=\"stat-block\"><p><strong>Stealth</strong> DC 22 (trained)</p>"
            + "<p><strong>Description</strong> Blades whirl out of the floor.</p><hr>"
            + "<p><strong>Disable</strong> DC 22 Thievery</p>"))
        #expect(html.contains("<p><strong>Routine</strong> <span class=\"action-glyph\">"
            + "\(ActionIcons.character(for: .one))</span> The blades spin.</p>"
            + "<p><strong>Reset</strong> One minute.</p></section>"))
        #expect(!html.contains("Speed"))
        #expect(html.contains("<p><strong>Disable</strong> DC 22 Thievery</p><p><strong>AC</strong> 10</p>"
            + "<p><strong>HP</strong> 1</p>"))
        #expect(!html.contains("Fort"))
    }

    @Test("A hazard's defenses leave out a zero AC, each zero save and zero HP")
    func hazardDefenses() {
        var trap = Creature(key: "custom.H2", name: "Haunted Mirror", game: .pathfinder)
        trap.kind = .hazard
        trap.hazard = HazardDetails(stealth: 10, description: "A mirror.")
        var details = DefenseDetails()
        details.hardness = 5
        trap.defenses = Defenses(armorClass: 0, fortitude: 8, reflex: 0, will: -2, hitPoints: 20, details: details)
        #expect(page(trap).contains("<p><strong>Fort</strong> +8; <strong>Will</strong> –2</p>"
            + "<p><strong>Hardness</strong> 5; <strong>HP</strong> 20</p>"))
        trap.defenses = Defenses(armorClass: 0, fortitude: 0, reflex: 0, will: 0, hitPoints: 0)
        #expect(!page(trap).contains("<strong>HP</strong>"))
        #expect(!page(trap).contains("<strong>AC</strong>"))
    }

    @Test("A Strike's trait links to its page when the catalog has one")
    func strikeTraits() {
        var creature = fighter()
        creature.strikes[0].traits = ["agile", "versatile-p"]
        let html = page(creature) { $0 == "versatile-p" ? "Versatile P" : nil }
        #expect(html.contains("+1 longsword +12 (agile, <a href=\"trait:versatile-p\">versatile p</a>), "))
    }

    @Test("A Strike's name is lowercased, as the import and the card print it")
    func strikeName() {
        var creature = fighter()
        creature.strikes[0].name = "Longsword"
        #expect(page(creature).contains("</span> longsword +12 ("))
    }

    @Test("Text from the stat block is escaped")
    func escaping() {
        var creature = fighter()
        creature.name = "Bob <the> \"Great\" & Co"
        #expect(page(creature).contains("<h1>Bob &lt;the&gt; &quot;Great&quot; &amp; Co</h1>"))
    }

    // MARK: Helpers

    private func page(_ creature: Creature, traitLabel: @escaping (String) -> String? = { _ in nil }) -> String {
        CreaturePageHTML(creature: creature, traitLabel: traitLabel).html
    }

    private func fighter() -> Creature {
        var creature = Creature(key: "custom.F1", name: "Valeros", game: .pathfinder)
        creature.level = 3
        creature.senses = Senses(perception: 7, details: "", senses: ["darkvision"])
        creature.languages = ["Common", "Kelish"]
        creature.skills = [Skill(name: "Athletics", modifier: 11), Skill(name: "Warfare Lore", modifier: 6,
                                                                         details: "+8 vs. orcs")]
        creature.attributes = AttributeModifiers(strength: 4, dexterity: 2, constitution: 2, intelligence: 1,
                                                 wisdom: 0, charisma: -1)
        creature.items = ["+1 longsword", "steel shield"]
        creature.speeds = [Speed(type: "land", feet: 20), Speed(type: "climb", feet: 10)]
        var strike = Strike(name: "+1 longsword", isRanged: false, attackBonus: 12, traits: ["versatile-p"],
                            damage: [DamagePart(formula: "1d8+4", type: "slashing")])
        strike.effects = ["Grab"]
        creature.strikes = [strike]
        var sweep = Ability(name: "Sweep", cost: .two, section: .offensive, text: RulesText(
            "Each foe takes *1d6 slashing* damage, {{check:reflex:20:basic}}.\n---\nThen it is **off-guard**."))
        sweep.traits = ["flourish"]
        sweep.frequency = "1/round"
        creature.abilities = [
            Ability(name: "Bravery", cost: .none, section: .defensive, text: "Fear helps less."),
            Ability(name: "Frightful Presence", cost: .none, section: .interaction, text: "An aura."),
            sweep
        ]
        return creature
    }
}

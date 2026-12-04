import Bestiary
import Foundation

/// A custom creature's or hazard's page, written from its stat block in the classes the imported pages use
/// (CompendiumImport's `CreatureBlock` and `HazardBlock`), so it looks like theirs: header with art, trait tags, then
/// the stat block in Paizo's order.
struct CreaturePageHTML {
    let creature: Creature
    /// A trait's label when the catalog has a page for it, which the tag then links to; nil otherwise.
    let traitLabel: (String) -> String?

    var html: String {
        header + traits + "<section class=\"stat-block\">\(statBlock)</section>"
    }

    // MARK: Header and traits

    private var header: String {
        let kind = creature.kind == .hazard ? "Hazard" : "Creature"
        let path = "creature/" + creature.key
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        let source = "fieldguide:///images/" + encoded
        return "<header class=\"entry-header\"><img class=\"art\" src=\"\(source)\" alt=\"\" onerror=\"this.remove()\">"
            + "<div><h1>\(PageText.escape(creature.name))</h1>"
            + "<p class=\"subtitle\">\(kind) \(creature.level)</p></div></header>"
    }

    private var traits: String {
        let line = creature.traits
        var tags: [String] = []
        if !line.rarity.isEmpty, line.rarity != "common" {
            tags.append(tag(line.rarity, className: "trait rarity-\(PageText.escape(line.rarity))"))
        }
        if !line.size.isEmpty { tags.append("<span class=\"trait size\">\(PageText.escape(line.size))</span>") }
        tags += line.traits.map { tag($0, className: "trait") }
        return tags.isEmpty ? "" : "<div class=\"traits\">\(tags.joined(separator: " "))</div>"
    }

    private func tag(_ trait: String, className: String) -> String {
        let slug = trait.lowercased().replacingOccurrences(of: " ", with: "-")
        guard let label = traitLabel(slug) else {
            return "<span class=\"\(className)\">\(PageText.escape(PageText.title(trait)))</span>"
        }
        return "<a class=\"\(className)\" href=\"trait:\(PageText.escape(slug))\">\(PageText.escape(label))</a>"
    }

    // MARK: Stat block

    private var statBlock: String {
        let offense = CreatureOffenseHTML(creature: creature, traitLabel: traitLabel)
        guard let hazard = creature.hazard else {
            return [
                top, offense.abilities(.interaction), "<hr>", defenses, offense.abilities(.defensive), "<hr>",
                PageText.line("Speed", PageText.escape(StatBlockText.format(creature.speeds))),
                offense.strikes, offense.spellcasting, offense.abilities(.offensive)
            ].joined()
        }
        let stealth = (["DC \(hazard.stealth + 10)"] + [offense.inline(hazard.stealthDetails)])
            .filter { !$0.isEmpty }.joined(separator: " ")
        return [
            PageText.line("Stealth", stealth),
            PageText.line("Description", offense.inline(hazard.description)), "<hr>",
            PageText.line("Disable", offense.inline(hazard.disable)), hazardDefenses,
            offense.abilities(.defensive), offense.abilities(.interaction), offense.strikes,
            offense.abilities(.offensive),
            PageText.line("Routine", offense.inline(hazard.routine)),
            PageText.line("Reset", offense.inline(hazard.reset))
        ].joined()
    }

    private var top: String {
        let senses = creature.senses
        let perception = ([PageText.modifier(senses.perception)] + senses.senses + [senses.details])
            .filter { !$0.isEmpty }.joined(separator: "; ")
        let skills = creature.skills.map { skill in
            "\(skill.name) \(PageText.modifier(skill.modifier))" + (skill.details.isEmpty ? "" : " (\(skill.details))")
        }
        return [
            PageText.line("Perception", PageText.escape(perception)),
            PageText.line("Languages", PageText.escape(creature.languages.joined(separator: ", "))),
            PageText.line("Skills", PageText.escape(skills.joined(separator: ", "))),
            "<p class=\"attributes\">\(attributes)</p>",
            PageText.line("Items", PageText.escape(creature.items.joined(separator: ", ")))
        ].joined()
    }

    private var attributes: String {
        let values = creature.attributes
        return [("Str", values.strength), ("Dex", values.dexterity), ("Con", values.constitution),
                ("Int", values.intelligence), ("Wis", values.wisdom), ("Cha", values.charisma)]
            .map { "<strong>\($0.0)</strong> \(PageText.modifier($0.1))" }
            .joined(separator: ", ")
    }

    private var defenses: String {
        let defenses = creature.defenses
        var armorClass = "<strong>AC</strong> \(defenses.armorClass)"
        if !defenses.armorClassDetails.isEmpty { armorClass += " (\(PageText.escape(defenses.armorClassDetails)))" }
        let saves = [("Fort", defenses.fortitude), ("Ref", defenses.reflex), ("Will", defenses.will)]
            .map { "<strong>\($0.0)</strong> \(PageText.modifier($0.1))" }.joined(separator: ", ")
        let saveDetails = defenses.saveDetails.isEmpty ? "" : "; \(PageText.escape(defenses.saveDetails))"
        return "<p>\(armorClass); \(saves)\(saveDetails)</p><p>\(hitPoints)</p>"
    }

    /// A hazard's AC and saves, leaving out those it doesn't have (zero), as the import's `HazardBlock` does.
    private var hazardDefenses: String {
        let defenses = creature.defenses
        var parts = defenses.armorClass > 0 ? ["<strong>AC</strong> \(defenses.armorClass)"] : []
        for (label, value) in [("Fort", defenses.fortitude), ("Ref", defenses.reflex), ("Will", defenses.will)]
        where value != 0 {
            parts.append("<strong>\(label)</strong> \(PageText.modifier(value))")
        }
        let hitPoints = hitPoints
        return (parts.isEmpty ? "" : "<p>\(parts.joined(separator: "; "))</p>")
            + (hitPoints.isEmpty ? "" : "<p>\(hitPoints)</p>")
    }

    /// Hardness, HP (unless it has none), immunities, weaknesses and resistances.
    private var hitPoints: String {
        let defenses = creature.defenses
        var parts: [String] = []
        if defenses.hardness > 0 { parts.append("<strong>Hardness</strong> \(defenses.hardness)") }
        let details = defenses.hitPointDetails.isEmpty ? "" : ", \(PageText.escape(defenses.hitPointDetails))"
        if defenses.hitPoints > 0 { parts.append("<strong>HP</strong> \(defenses.hitPoints)\(details)") }
        let lists = [("Immunities", defenses.immunities.joined(separator: ", ")),
                     ("Weaknesses", adjustments(defenses.weaknesses)),
                     ("Resistances", adjustments(defenses.resistances))]
        for (label, text) in lists where !text.isEmpty {
            parts.append("<strong>\(label)</strong> \(PageText.escape(text))")
        }
        return parts.joined(separator: "; ")
    }

    /// "fire 10 (except magical)", with "(double resistance vs. …)" where the kit's text leaves it out.
    private func adjustments(_ values: [DamageAdjustment]) -> String {
        values.map { value in
            let doubled = value.doubleVersus.isEmpty
                ? "" : " (double resistance vs. \(value.doubleVersus.joined(separator: ", ")))"
            return StatBlockText.format([value]) + doubled
        }.joined(separator: ", ")
    }
}

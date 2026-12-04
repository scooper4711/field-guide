import Bestiary
import Foundation

/// The parts of a custom creature's page that take rules text: abilities, Strikes and spellcasting, written as
/// CompendiumImport's `CreatureAbilities` writes them for imported creatures.
struct CreatureOffenseHTML {
    let creature: Creature
    /// A trait's label when the catalog has a page for it, which a Strike's trait then links to; nil otherwise.
    let traitLabel: (String) -> String?

    /// The abilities in one part of the stat block: name, action glyph and traits, then their text.
    func abilities(_ section: AbilitySection) -> String {
        creature.abilities.filter { $0.section == section }.map { ability in
            let traits = ability.traits.isEmpty ? "" : " (\(PageText.escape(ability.traits.joined(separator: ", "))))"
            let frequency = ability.frequency.isEmpty
                ? "" : "<p><strong>Frequency</strong> \(PageText.escape(ability.frequency))</p>"
            return "<div class=\"ability\"><p class=\"ability-name\"><strong>\(PageText.escape(ability.name))</strong>"
                + " \(PageText.glyph(ability.cost))\(traits)</p>\(frequency)\(paragraphs(ability.text))</div>"
        }.joined()
    }

    /// "Melee ◆ +1 longsword +12 (versatile p), Damage 1d8+4 slashing", each trait linked to its page when the
    /// catalog has one.
    var strikes: String {
        creature.strikes.map { strike in
            let traits = strike.traits.map(trait) + [strike.areaNote].filter { !$0.isEmpty }.map(PageText.escape)
            let traitText = traits.isEmpty ? "" : " (\(traits.joined(separator: ", ")))"
            let damage = ([StatBlockText.format(strike.damage)] + strike.effects).filter { !$0.isEmpty }
                .joined(separator: " plus ")
            return "<p class=\"strike\"><strong>\(strike.isRanged ? "Ranged" : "Melee")</strong> "
                + "\(PageText.glyph(.one)) "
                + PageText.escape("\(strike.name.lowercased()) \(PageText.modifier(strike.attackBonus))") + traitText
                + (damage.isEmpty ? "" : ", <strong>Damage</strong> \(PageText.escape(damage))") + "</p>"
        }.joined()
    }

    /// "Arcane Innate Spells DC 20, attack +12; 2nd invisibility; Cantrips (2nd) light".
    var spellcasting: String {
        creature.spellcasting.map { entry in
            var header = "<strong>\(PageText.escape(entry.name))</strong>"
            if entry.difficultyClass > 0 { header += " DC \(entry.difficultyClass)" }
            if entry.attack != 0 { header += ", attack \(PageText.modifier(entry.attack))" }
            let ranks = entry.ranks.map { rank in
                let note = rank.note.isEmpty ? "" : " (\(PageText.escape(rank.note)))"
                let spells = rank.spells.map { spell in
                    PageText.escape(spell.name + (spell.note.isEmpty ? "" : " (\(spell.note))"))
                }
                return "<strong>\(label(of: rank))</strong>\(note) \(spells.joined(separator: ", "))"
            }
            return "<p class=\"spellcasting\">\(([header] + ranks).joined(separator: "; "))</p>"
        }.joined()
    }

    /// Rules text on one line, for a labeled line such as a hazard's Disable: paragraphs separated by breaks.
    func inline(_ text: RulesText) -> String {
        text.paragraphs.compactMap { paragraph in
            guard case let .runs(runs) = paragraph else { return nil }
            return runs.map(html).joined()
        }.joined(separator: "<br>")
    }

    // MARK: Helpers

    /// A Strike's trait, lowercase as Paizo prints it, linked when the catalog has its page.
    private func trait(_ trait: String) -> String {
        let slug = trait.lowercased().replacingOccurrences(of: " ", with: "-")
        let text = PageText.escape(trait.replacingOccurrences(of: "-", with: " "))
        guard traitLabel(slug) != nil else { return text }
        return "<a href=\"trait:\(PageText.escape(slug))\">\(text)</a>"
    }

    private func paragraphs(_ text: RulesText) -> String {
        text.paragraphs.map { paragraph in
            guard case let .runs(runs) = paragraph else { return "<hr>" }
            return "<p>\(runs.map(html).joined())</p>"
        }.joined()
    }

    /// A run of rules text. Glossary links keep their words only: they name the bestiary's glossary, which pages
    /// don't link to.
    private func html(_ run: RulesRun) -> String {
        switch run {
        case let .text(string, emphasis), let .link(string, _, emphasis): return emphasized(string, emphasis)
        case let .actions(cost): return PageText.glyph(cost)
        case let .damage(parts): return PageText.escape(StatBlockText.format(parts))
        case let .check(check):
            let statistic = check.statistic == "flat" ? "flat check" : check.statistic.capitalized
            return "DC \(check.difficultyClass) \(check.isBasic ? "basic " : "")\(PageText.escape(statistic))"
        }
    }

    private func emphasized(_ string: String, _ emphasis: TextEmphasis) -> String {
        switch emphasis {
        case .plain: PageText.escape(string)
        case .bold: "<strong>\(PageText.escape(string))</strong>"
        case .italic: "<em>\(PageText.escape(string))</em>"
        }
    }

    private func label(of rank: SpellRank) -> String {
        switch rank.kind {
        case .ranked: PageText.ordinal(rank.rank)
        case .cantrips: "Cantrips (\(PageText.ordinal(rank.rank)))"
        case .constant: "Constant (\(PageText.ordinal(rank.rank)))"
        }
    }
}

/// Small helpers for writing a page's HTML at run time, as CompendiumImport's `HTML` and `Words` do at import.
enum PageText {
    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// "<p><strong>Label</strong> value</p>", or nothing when the value is empty. `value` is HTML.
    static func line(_ label: String, _ value: String) -> String {
        value.isEmpty ? "" : "<p><strong>\(escape(label))</strong> \(value)</p>"
    }

    /// "+5" or "–2", with a true minus sign as Paizo prints it.
    static func modifier(_ value: Int) -> String {
        value < 0 ? "–\(-value)" : "+\(value)"
    }

    /// A trait such as "human" or "versatile-p" as a label: "Human", "Versatile P".
    static func title(_ text: String) -> String {
        text.replacingOccurrences(of: "-", with: " ").split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// The action icon in the Pathfinder-Icons font; nothing for an ability that takes no action.
    static func glyph(_ cost: ActionCost) -> String {
        cost == .none ? "" : "<span class=\"action-glyph\">\(ActionIcons.character(for: cost))</span>"
    }

    static func ordinal(_ rank: Int) -> String {
        let suffix = switch rank {
        case 1: "st"
        case 2: "nd"
        case 3: "rd"
        default: "th"
        }
        return "\(rank)\(suffix)"
    }
}

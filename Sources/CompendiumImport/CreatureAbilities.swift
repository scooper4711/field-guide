import CreatureImport
import FieldGuideKit
import Foundation

/// A creature's Strikes, abilities and spellcasting, from its embedded items.
struct CreatureAbilities {
    let items: [JSONValue]
    let context: PageContext
    /// The creature's formula values, its level.
    let creature: FormulaValues

    /// The `action` items of one stat-block section: interaction, defensive or offensive.
    func html(category: String) -> String {
        items.filter { $0["type"].string == "action" && $0[path: "system.category"].string == category }
            .map(ability)
            .joined()
    }

    func ability(_ item: JSONValue) -> String {
        let system = item["system"]
        let glyph = Formatting.actionGlyph(type: system[path: "actionType.value"].string,
                                           count: system[path: "actions.value"].optionalInt)
        let traits = Self.traitLabels(of: item).map(HTML.escape)
        let traitText = traits.isEmpty ? "" : " (\(traits.joined(separator: ", ")))"
        var values = creature
        values.values.merge(FormulaValues.level(system[path: "level.value"].int).values) { creature, _ in creature }
        let description = context.enrich(system[path: "description.value"].string, values: values)
        return "<div class=\"ability\"><p class=\"ability-name\"><strong>\(HTML.escape(Self.name(of: item)))</strong>"
            + " \(glyph)\(traitText)</p>\(description)</div>"
    }

    /// The ability's name as the Actions list shows it: "(Lich) Drain Soul Cage" is "Drain Soul Cage (Lich)", and
    /// "(Mythic) Remove a Condition" is "Remove a Condition" (`ParenthesisTraits`, #192).
    static func name(of item: JSONValue) -> String {
        let name = item["name"].string
        return ParenthesisTraits.renaming(name)?.name ?? name
    }

    /// The ability's traits, and those its parenthesis became that its name no longer says: "(Mythic) Remove a
    /// Condition" gets mythic, while "Drain Soul Cage (Lich)" shows Lich in its name already (#192).
    static func traitLabels(of item: JSONValue) -> [String] {
        var labels = item[path: "system.traits.value"].strings.map(Words.label)
        guard let renaming = ParenthesisTraits.renaming(item["name"].string) else { return labels }
        for trait in renaming.traits where !renaming.name.contains(trait) {
            let label = trait.lowercased()
            if !labels.contains(label) { labels.append(label) }
        }
        return labels
    }

    /// "Melee ◆ jaws +12 (reach 10 feet), Damage 2d8+6 piercing plus Grab".
    func strikes(in system: GameSystem) -> String {
        let abilityNames = Dictionary(
            items.filter { $0["type"].string == "action" }.map { ($0[path: "system.slug"].string, $0["name"].string) },
            uniquingKeysWith: { first, _ in first }
        )
        let traits = context.traits(system)
        return items.filter { $0["type"].string == "melee" }
            .map { strike($0, abilityNames: abilityNames, traits: traits) }.joined()
    }

    /// Its traits link to their pages; range text stays plain.
    private func strike(_ item: JSONValue, abilityNames: [String: String], traits glossary: TraitsHTML) -> String {
        let system = item["system"]
        let range = system["range"]
        var traits = system[path: "traits.value"].strings.map { glossary.link($0, text: Words.label($0)) }
        if let increment = range["increment"].optionalInt {
            traits.append("range increment \(increment) feet")
        } else if let maximum = range["max"].optionalInt {
            traits.append("range \(maximum) feet")
        }
        let kind = range.isNull ? "Melee" : "Ranged"
        let traitText = traits.isEmpty ? "" : " (\(traits.joined(separator: ", ")))"
        let effects = system[path: "attackEffects.value"].strings.map { abilityNames[$0] ?? Words.label($0) }
        let damage = ([Self.damage(system["damageRolls"])] + effects).filter { !$0.isEmpty }.joined(separator: " plus ")
        return "<p class=\"strike\"><strong>\(kind)</strong> \(HTML.actionGlyph("1")) "
            + HTML.escape("\(item["name"].string.lowercased()) \(Words.modifier(system[path: "bonus.value"].int))")
            + traitText
            + (damage.isEmpty ? "" : ", <strong>Damage</strong> \(HTML.escape(damage))") + "</p>"
    }

    /// The damage parts, the one with a modifier first, persistent last.
    static func damage(_ rolls: JSONValue) -> String {
        let parts = rolls.object.keys.sorted().map { key -> (text: String, rank: Int) in
            let roll = rolls[key]
            let formula = roll["damage"].string.replacingOccurrences(of: " ", with: "")
            let category = roll["category"].string
            let text = [formula, category, Words.label(roll["damageType"].string)].filter { !$0.isEmpty }
                .joined(separator: " ")
            return (text, damageRank(category: category, formula: formula))
        }
        return parts.sorted { $0.rank < $1.rank }.map(\.text).joined(separator: " plus ")
    }

    func spellcasting(creatureLevel: Int) -> String {
        Spellcasting(items: items, context: context).html(creatureLevel: creatureLevel)
    }

    /// Where a damage part sorts: untyped with a modifier, untyped, typed, then persistent.
    private static func damageRank(category: String, formula: String) -> Int {
        switch category {
        case "persistent": 3
        case "": formula.contains("+") ? 0 : 1
        default: 2
        }
    }
}

/// Spells grouped under their spellcasting entry by rank, as the stat block lists them.
struct Spellcasting {
    let items: [JSONValue]
    let context: PageContext

    func html(creatureLevel: Int) -> String {
        let spells = items.filter { $0["type"].string == "spell" }
        return items.filter { $0["type"].string == "spellcastingEntry" }.map { entry in
            let entrySpells = spells.filter { $0[path: "system.location.value"].string == entry["_id"].string }
            return entryHTML(entry, spells: entrySpells, creatureLevel: creatureLevel)
        }.joined()
    }

    private func entryHTML(_ entry: JSONValue, spells: [JSONValue], creatureLevel: Int) -> String {
        let system = entry["system"]
        let cantripRank = system[path: "autoHeightenLevel.value"].optionalInt ?? max(1, (creatureLevel + 1) / 2)
        let groups = system[path: "prepared.value"].string == "prepared"
            ? preparedGroups(system["slots"], spells: spells, cantripRank: cantripRank)
            : listedGroups(spells, cantripRank: cantripRank)
        var header = "<strong>\(HTML.escape(entry["name"].string))</strong>"
        let dc = system[path: "spelldc.dc"].int
        if dc > 0 { header += " DC \(dc)" }
        let attack = system[path: "spelldc.value"].int
        if attack != 0 { header += ", attack \(Words.modifier(attack))" }
        let ranks = groups.map { "<strong>\($0.label)</strong> \($0.spells.joined(separator: ", "))" }
        return "<p class=\"spellcasting\">\(([header] + ranks).joined(separator: "; "))</p>"
    }

    private struct Group {
        var order: Int
        var label: String
        var spells: [String]
    }

    /// Innate, spontaneous and focus spells: each spell under its own (heightened) rank.
    private func listedGroups(_ spells: [JSONValue], cantripRank: Int) -> [Group] {
        var groups: [String: Group] = [:]
        for spell in spells {
            let (name, isConstant) = listedName(spell)
            let isCantrip = spell[path: "system.traits.value"].strings.contains("cantrip")
            let rank = isCantrip ? cantripRank : listedRank(spell)
            let empty = emptyGroup(rank: rank, isConstant: isConstant, isCantrip: isCantrip)
            groups[empty.label, default: empty].spells.append(context.link(copyOf: spell, name: name))
        }
        return groups.values.sorted { $0.order < $1.order }
    }

    /// Prepared spells: the slots list which spells are prepared at each rank, with repeats.
    private func preparedGroups(_ slots: JSONValue, spells: [JSONValue], cantripRank: Int) -> [Group] {
        let byID = Dictionary(spells.map { ($0["_id"].string, $0) }, uniquingKeysWith: { first, _ in first })
        return (0...10).reversed().compactMap { slotRank in
            let prepared = slots["slot\(slotRank)"]["prepared"].array.compactMap { byID[$0["id"].string] }
            guard !prepared.isEmpty else { return nil }
            let label = slotRank == 0 ? "Cantrips (\(ordinal(cantripRank)))" : ordinal(slotRank)
            return Group(order: slotRank == 0 ? 100 : 10 - slotRank, label: label, spells: counted(prepared))
        }
    }

    private func counted(_ spells: [JSONValue]) -> [String] {
        var order: [String] = []
        var counts: [String: (spell: JSONValue, count: Int)] = [:]
        for spell in spells {
            let name = listedName(spell).name
            if counts[name] == nil { order.append(name) }
            counts[name, default: (spell, 0)].count += 1
        }
        return order.compactMap { name in
            counts[name].map { context.link(copyOf: $0.spell, name: name) + ($0.count > 1 ? " (×\($0.count))" : "") }
        }
    }

    /// The spell's name without "(Constant)" or "(At Will)", and whether it is constant.
    private func listedName(_ spell: JSONValue) -> (name: String, isConstant: Bool) {
        var name = spell["name"].string
        let isConstant = name.hasSuffix("(Constant)")
        for suffix in ["(Constant)",
                       "(At Will)"] where name.hasSuffix(suffix) { name = String(name.dropLast(suffix.count)) }
        name = name.trimmingCharacters(in: .whitespaces).lowercased()
        let atWill = spell["name"].string.hasSuffix("(At Will)") ? " (at will)" : ""
        let uses = spell[path: "system.location.uses.max"].int
        return (name + atWill + (uses > 1 ? " (×\(uses))" : ""), isConstant)
    }

    private func listedRank(_ spell: JSONValue) -> Int {
        spell[path: "system.location.heightenedLevel"].optionalInt ?? spell[path: "system.level.value"].int
    }

    /// The group a listed spell goes in: constants last, then cantrips, then the ranks from highest down.
    private func emptyGroup(rank: Int, isConstant: Bool, isCantrip: Bool) -> Group {
        if isConstant { return Group(order: 200 + rank, label: "Constant (\(ordinal(rank)))", spells: []) }
        if isCantrip { return Group(order: 100, label: "Cantrips (\(ordinal(rank)))", spells: []) }
        return Group(order: 10 - rank, label: ordinal(rank), spells: [])
    }

    private func ordinal(_ rank: Int) -> String {
        "\(rank)\(ordinalSuffix(rank))"
    }

    private func ordinalSuffix(_ rank: Int) -> String {
        switch rank {
        case 1: "st"
        case 2: "nd"
        case 3: "rd"
        default: "th"
        }
    }
}

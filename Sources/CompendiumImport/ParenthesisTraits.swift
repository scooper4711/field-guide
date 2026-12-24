import CreatureImport
import FieldGuideKit
import Foundation

/// Actions whose name opens with a parenthesis saying whose ability it is, such as "(Horned Dragon) Apex Dominance".
/// Stephen's rules (field-guide#188): the parenthesis moves to the end of the name, so the action sorts by its own
/// name, and its words become one trait of the action. "(Mythic)" is dropped instead and becomes the Mythic trait. An
/// Affinity Ablaze ability ("(Affinity Ablaze) Arms of Balance: Walking the Cardinal Paths") keeps only its own name,
/// and its school becomes a second trait. A moved trait's tag links to the one creature, archetype, ancestry or
/// background of its name, or to the entry `linkedEntries` names.
struct ParenthesisTraits {
    /// An action's name once its opening parenthesis moved, and the traits its words became, as labels.
    struct Renaming: Equatable {
        let name: String
        let traits: [String]
    }

    /// An entry a moved trait may link to.
    struct LinkCandidate {
        let id: String
        let system: GameSystem
        let category: EntryCategory
        let name: String
    }

    /// Entries Stephen chose for traits that no entry is named for (his "Link to" column, 2026-12-08).
    static let linkedEntries: [String: String] = Dictionary(uniqueKeysWithValues: [
        "Adamantine", "Cinder", "Conspirator", "Coral", "Despair", "Diabolic", "Empyreal", "Fortune", "Horned",
        "Mirage", "Omen", "Phase", "Requiem", "Resurrection", "Rune", "Whisper"
    ].map { ("\($0) Dragon", "\($0) Dragon (Adult)") }).merging(["Bulwark": "Stone Bulwark"]) { first, _ in first }
    /// Traits Stephen wants left unlinked whatever entries the catalog has.
    static let unlinked: Set<String> = [
        "Beheaded", "Blackfrost Dead", "Castrovelian", "Clockwork Creature", "Cryptid, Experimental", "Cryptid, Mutant",
        "Cryptid, Primeval", "Cryptid, Rumored", "Digital Ghost", "Divine Warden", "Floodslain"
    ]
    /// The categories whose entries a trait links to by name.
    static let linkedCategories: Set<EntryCategory> = [.bestiary, .archetypes, .ancestries, .backgrounds]

    /// The documents, renamed where their name opens with a parenthesis.
    private(set) var documents: [SourceDocument] = []
    /// Foundry's names of the renamed documents, by UUID: links name them so.
    private(set) var formerNames: [String: String] = [:]
    /// The labels of the traits each renamed document got, by UUID.
    private(set) var movedTraits: [String: [String]] = [:]

    init(documents: [SourceDocument]) {
        for document in documents { self.documents.append(renamed(document)) }
    }

    /// "(Horned Dragon) Apex Dominance" as "Apex Dominance (Horned Dragon)" with the trait Horned Dragon; nil for a
    /// name that doesn't open with a parenthesis.
    static func renaming(_ name: String) -> Renaming? {
        guard name.hasPrefix("("), let close = name.firstIndex(of: ")") else { return nil }
        let word = name[name.index(after: name.startIndex)..<close].trimmingCharacters(in: .whitespaces)
        let rest = name[name.index(after: close)...].trimmingCharacters(in: .whitespaces)
        guard !word.isEmpty, !rest.isEmpty else { return nil }
        if word == "Mythic" { return Renaming(name: rest, traits: [word]) }
        if word == "Affinity Ablaze", let colon = rest.range(of: ": ") {
            return Renaming(name: "\(rest[colon.upperBound...]) (\(word))",
                            traits: [word, String(rest[..<colon.lowerBound])])
        }
        return Renaming(name: "\(rest) (\(word))", traits: [word])
    }

    /// A trait's slug: "Winter's Roar" is `winters-roar`, "Vampire, Nosferatu" `vampire-nosferatu`.
    static func slug(of label: String) -> String {
        label.lowercased().filter { $0 != "'" && $0 != "’" }
            .split { !$0.isLetter && !$0.isNumber }.joined(separator: "-")
    }

    /// `glossary` with the moved traits Foundry doesn't have.
    func registered(in glossary: TraitGlossary) -> TraitGlossary {
        var result = glossary
        for document in documents {
            for label in movedTraits[document.uuid] ?? [] {
                result.add(label, slug: Self.slug(of: label), in: document.system)
            }
        }
        return result
    }

    /// Lets `links` find the renamed documents by Foundry's names too.
    func register(in links: inout LinkIndex) {
        for document in documents {
            if let former = formerNames[document.uuid] { links.add(formerName: former, of: document) }
        }
    }

    /// The entries a moved trait may link to: the documents, and the journal pages that are entries of their own.
    static func candidates(documents: [SourceDocument], pages: [JournalPage]) -> [LinkCandidate] {
        documents.map { LinkCandidate(id: $0.uuid, system: $0.system, category: $0.category, name: $0.name) }
            + pages.map { LinkCandidate(id: $0.uuid, system: $0.system, category: $0.category, name: $0.name) }
    }

    /// The entry each renamed document's moved traits link to, by document UUID and then trait slug. A trait that
    /// has a description in `glossary` opens that instead, unless Stephen's table chose its entry (Stephen: "zombie et
    /// al should open their trait page when a trait page exists").
    func entryLinks(among candidates: [LinkCandidate],
                    glossary: TraitGlossary = TraitGlossary()) -> [String: [String: String]] {
        let byName = Dictionary(grouping: candidates) { "\($0.system.rawValue).\($0.name.lowercased())" }
        let systems = Dictionary(documents.map { ($0.uuid, $0.system) }, uniquingKeysWith: { first, _ in first })
        return movedTraits.reduce(into: [:]) { links, moved in
            guard let system = systems[moved.key] else { return }
            for label in moved.value where Self.linkedEntries[label] != nil
                || glossary.description(of: Self.slug(of: label), in: system) == nil {
                guard let target = Self.target(of: label, in: system, byName: byName) else { continue }
                links[moved.key, default: [:]][Self.slug(of: label)] = target
            }
        }
    }

    private static func target(of label: String, in system: GameSystem,
                               byName: [String: [LinkCandidate]]) -> String? {
        guard !unlinked.contains(label) else { return nil }
        let chosen = linkedEntries[label]
        let named = byName["\(system.rawValue).\((chosen ?? label).lowercased())"] ?? []
        let matches = chosen == nil ? named.filter { linkedCategories.contains($0.category) } : named
        return matches.count == 1 ? matches[0].id : nil
    }

    private mutating func renamed(_ document: SourceDocument) -> SourceDocument {
        guard document.category == .actions, let renaming = Self.renaming(document.name) else { return document }
        formerNames[document.uuid] = document.name
        movedTraits[document.uuid] = renaming.traits
        let slugs = document.systemData[path: "traits.value"].strings
        let added = renaming.traits.map(Self.slug(of:)).filter { !slugs.contains($0) }
        var copy = document
        copy.json = document.json.setting("name", to: .string(renaming.name))
            .setting("system.traits.value", to: .array((slugs + added).map(JSONValue.string)))
        return copy
    }
}

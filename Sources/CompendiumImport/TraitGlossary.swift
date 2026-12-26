import CreatureImport
import FieldGuideKit
import Foundation

/// Trait labels and descriptions from the system's language files. A description's localization key comes
/// from `traitDescriptions` in `src/scripts/config/traits.ts`, else `PF2E.TraitDescription<Slug>`; a trait
/// with a value, such as `reach-10` or `deadly-d10`, uses the description of `reach` or `deadly`.
public struct TraitGlossary: Sendable {
    /// Slug → localization key, from `traits.ts`.
    private let descriptionKeys: [String: String]
    private let localizers: [GameSystem: Localizer]
    /// Labels of traits Foundry doesn't have, by `<system>.<slug>`: the ones `ParenthesisTraits` makes.
    private var addedLabels: [String: String] = [:]
    /// By label, the trait whose description goes with it (`describedSlug`).
    private var describedSlugs: [GameSystem: [String: String]] = [:]

    public init(descriptionKeys: [String: String] = [:], localizers: [GameSystem: Localizer] = [:]) {
        self.descriptionKeys = descriptionKeys
        self.localizers = localizers
        for system in localizers.keys {
            let described = descriptionKeys.keys.sorted().filter { description(ofExactly: $0, in: system) != nil }
            describedSlugs[system] = Dictionary(described.map { (label(of: $0, in: system), $0) }) { first, _ in first }
        }
    }

    /// Reads `traits.ts` from the repository. Starfinder prefers `sf2e-overrides-en.json`.
    public init(repository: URL, localizer: Localizer) {
        let config = repository.appendingPathComponent("src/scripts/config/traits.ts")
        let source = (try? String(contentsOf: config, encoding: .utf8)) ?? ""
        let overrides = repository.appendingPathComponent("static/lang/sf2e-overrides-en.json")
        let starfinder = (try? JSONValue(contentsOf: overrides)).map { localizer.preferring([$0]) } ?? localizer
        self.init(descriptionKeys: Self.descriptionKeys(in: source),
                  localizers: [.pathfinder: localizer, .starfinder: starfinder])
    }

    /// "Deadly d10" for `deadly-d10`: the localized label, else the words capitalized.
    public func label(of slug: String, in system: GameSystem) -> String {
        localizers[system]?.text(for: "PF2E.Trait" + Self.pascalCase(slug))
            ?? addedLabels["\(system.rawValue).\(slug)"] ?? Words.title(slug)
    }

    /// Adds a trait of the importer's own, unless Foundry has one of that slug. An added trait has a description
    /// only if one is written for exactly its slug: "Secret Society" doesn't take the description of `secret`.
    mutating func add(_ label: String, slug: String, in system: GameSystem) {
        guard localizers[system]?.text(for: "PF2E.Trait" + Self.pascalCase(slug)) == nil else { return }
        addedLabels["\(system.rawValue).\(slug)"] = label
    }

    /// The description HTML of a trait, or of the trait without its trailing values; nil when it has none.
    public func description(of slug: String, in system: GameSystem) -> String? {
        if addedLabels["\(system.rawValue).\(slug)"] != nil { return description(ofExactly: slug, in: system) }
        let words = slug.split(separator: "-").map(String.init)
        for count in (1...max(words.count, 1)).reversed() {
            if let text = description(ofExactly: words.prefix(count).joined(separator: "-"), in: system) {
                return text
            }
        }
        return nil
    }

    /// The trait whose description a tap on `slug` opens: itself, else the one that goes by the same name, as
    /// `hryngar` for the older `duergar`, which Foundry labels Hryngar too; nil when neither has a description.
    func describedSlug(of slug: String, in system: GameSystem) -> String? {
        if description(of: slug, in: system) != nil { return slug }
        guard addedLabels["\(system.rawValue).\(slug)"] == nil else { return nil }
        return describedSlugs[system]?[label(of: slug, in: system)]
    }

    private func description(ofExactly slug: String, in system: GameSystem) -> String? {
        guard !slug.isEmpty else { return nil }
        let key = descriptionKeys[slug] ?? "PF2E.TraitDescription" + Self.pascalCase(slug)
        let text = localizers[system]?.text(for: key) ?? ""
        return text.isEmpty ? nil : text
    }

    static func pascalCase(_ slug: String) -> String {
        slug.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
    }

    /// The `slug: "PF2E.Key"` pairs of every `const …Descriptions = { … };` object.
    static func descriptionKeys(in source: String) -> [String: String] {
        let block = /const \w+Descriptions\b[^=]*= \{(?<body>[^}]*)\}/
        let pair = /^\s*"?(?<slug>[\w-]+)"?:\s*"(?<key>[\w.]+)",?\s*$/.anchorsMatchLineEndings()
        var keys: [String: String] = [:]
        for match in source.matches(of: block) {
            for entry in match.output.body.matches(of: pair) {
                keys[String(entry.output.slug)] = String(entry.output.key)
            }
        }
        return keys
    }
}

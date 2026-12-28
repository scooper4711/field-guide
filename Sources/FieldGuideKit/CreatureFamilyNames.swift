import Bestiary

extension CreatureFamily {
    /// The names `Facet.creatureFamily` holds for a creature with these traits, from narrow to broad, such as "troll"
    /// and "humanoid"; empty when no trait says what the creature is. The order is what they mean: an app that doesn't
    /// know the first takes the next.
    public static func names(forTraits traits: [String]) -> [String] {
        let family = CreatureFamily(traits: traits)
        return [family, family?.broader].compactMap { $0?.rawValue }
    }
}

extension EntrySummary {
    /// What sort of creature a Bestiary entry is, for the icon that stands in for its art; nil when unknown.
    public var creatureFamily: CreatureFamily? { CreatureFamily(firstKnownOf: values(of: .creatureFamily)) }
}

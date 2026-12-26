import FieldGuideKit
import Foundation

/// The row of trait tags under an entry's name: rarity (unless common), size, then the traits.
struct TraitsHTML {
    let glossary: TraitGlossary
    let system: GameSystem

    /// `entries` are the entries some of the traits link to instead of their description, by slug: an action's
    /// traits from its parenthesis (`ParenthesisTraits`).
    func html(rarity: String, size: String = "", traits: [String], entries: [String: String] = [:]) -> String {
        var tags: [String] = []
        if !rarity.isEmpty, rarity != "common" { tags.append(tag(slug: rarity, className: "trait rarity-\(rarity)")) }
        if let size = Formatting.sizes[size] { tags.append("<span class=\"trait size\">\(size)</span>") }
        tags += traits.map { slug in
            guard let entry = entries[slug] else { return tag(slug: slug, className: "trait") }
            let label = HTML.escape(glossary.label(of: slug, in: system))
            return "<a class=\"trait\" href=\"entry:\(HTML.escape(entry))\">\(label)</a>"
        }
        return tags.isEmpty ? "" : "<div class=\"traits\">\(tags.joined(separator: " "))</div>"
    }

    /// `text` linked to the trait's page when the trait has a description, else plain: a Strike's traits, written
    /// lowercase as Paizo prints them.
    func link(_ slug: String, text: String) -> String {
        guard let described = glossary.describedSlug(of: slug, in: system) else { return HTML.escape(text) }
        return "<a href=\"trait:\(HTML.escape(described))\">\(HTML.escape(text))</a>"
    }

    /// Display labels for filtering.
    func labels(_ traits: [String]) -> [String] {
        traits.map { glossary.label(of: $0, in: system) }
    }

    private func tag(slug: String, className: String) -> String {
        let label = HTML.escape(glossary.label(of: slug, in: system))
        guard let described = glossary.describedSlug(of: slug, in: system) else {
            return "<span class=\"\(className)\">\(label)</span>"
        }
        return "<a class=\"\(className)\" href=\"trait:\(HTML.escape(described))\">\(label)</a>"
    }
}

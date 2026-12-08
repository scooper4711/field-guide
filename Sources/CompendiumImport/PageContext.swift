import CreatureImport
import FieldGuideKit
import Foundation

/// What page builders share: enrichment, links, traits and images.
final class PageContext {
    let enricher: Enricher
    let links: LinkIndex
    let glossary: TraitGlossary
    let images: ImageCollector
    /// The entries an action's traits from its parenthesis link to, by action and slug (`ParenthesisTraits`).
    var traitEntries: [String: [String: String]] = [:]

    init(enricher: Enricher, links: LinkIndex, glossary: TraitGlossary, images: ImageCollector) {
        self.enricher = enricher
        self.links = links
        self.glossary = glossary
        self.images = images
    }

    func enrich(_ html: String, values: FormulaValues = FormulaValues()) -> String {
        enricher.enrich(html, values: values)
    }

    /// Enriches text that may be plain or HTML, for one-line fields such as triggers.
    func inline(_ text: String) -> String {
        let enriched = enrich(text)
        return enriched.replacingOccurrences(of: #"^\s*<p>(.*)</p>\s*$"#, with: "$1", options: .regularExpression)
    }

    /// A link to the entry a `Compendium.…` UUID names, or its name as plain text.
    func link(uuid: String, name: String) -> String {
        guard let target = links.entryID(forLink: uuid) else { return HTML.escape(name) }
        return HTML.link(name, to: "entry:\(target)")
    }

    /// A link to the compendium entry an embedded item (a spell or a creature's gear) was copied from, or its name
    /// as plain text when it names none or the catalog lacks it.
    func link(copyOf item: JSONValue, name: String) -> String {
        let source = item[path: "_stats.compendiumSource"].string
        let sourceID = source.isEmpty ? item[path: "flags.core.sourceId"].string : source
        return sourceID.isEmpty ? HTML.escape(name) : link(uuid: sourceID, name: name)
    }

    func traits(_ system: GameSystem) -> TraitsHTML { TraitsHTML(glossary: glossary, system: system) }
}

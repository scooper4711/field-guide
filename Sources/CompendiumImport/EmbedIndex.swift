import FieldGuideKit
import Foundation

/// The items an `@Embed[…]` can show in place, by entry ID, and the header and traits an embed may ask for.
/// The class, ancestry and archetype journals are built from these: each feature or feat is an embed.
public struct EmbedIndex {
    private var documents: [String: SourceDocument] = [:]
    private let glossary: TraitGlossary

    public init(documents: [SourceDocument] = [], glossary: TraitGlossary = TraitGlossary()) {
        self.glossary = glossary
        for document in documents { self.documents[document.uuid] = document }
    }

    func document(_ entryID: String) -> SourceDocument? { documents[entryID] }

    /// The item's name, linked to its entry, with its actions and kind and level: "Mobility ◆ Feat 2".
    func header(of document: SourceDocument) -> String {
        let system = document.systemData
        let glyph = Formatting.actionGlyph(type: system[path: "actionType.value"].string,
                                           count: system[path: "actions.value"].optionalInt)
        let level = system[path: "level.value"].optionalInt.map { " \($0)" } ?? ""
        let kind = HTML.escape(Words.title(document.type)) + level
        return "<h3>\(HTML.link(document.name, to: "entry:\(document.uuid)"))\(glyph.isEmpty ? "" : " \(glyph)")"
            + "<span style=\"float:right\">\(kind)</span></h3>"
    }

    /// The item's trait tags, as its own page shows them.
    func traits(of document: SourceDocument) -> String {
        let traits = document.systemData["traits"]
        return TraitsHTML(glossary: glossary, system: document.system)
            .html(rarity: traits["rarity"].string, traits: traits["value"].strings)
    }
}

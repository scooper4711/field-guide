import FieldGuideKit
import Foundation

/// Every imported entry by the ways Foundry links to it: `Compendium.<system>.<pack>.<Item|Actor>.<id>`,
/// or with the document's name in place of its ID.
public struct LinkIndex: Sendable {
    /// `<system>.<pack link name>.<id or lowercased name>` → entry ID.
    private var targets: [String: String] = [:]
    private var names: [String: String] = [:]
    /// Foundry's names of entries the importer renamed, by entry ID.
    private var formerNames: [String: String] = [:]

    public init(documents: [SourceDocument] = []) {
        for document in documents { add(document) }
    }

    public mutating func add(_ document: SourceDocument) {
        let pack = "\(document.system.rawValue).\(document.pack.linkName)"
        targets["\(pack).\(document.json["_id"].string)"] = document.uuid
        let nameKey = "\(pack).\(document.name.lowercased())"
        if targets[nameKey] == nil { targets[nameKey] = document.uuid }
        names[document.uuid] = document.name
    }

    /// The entry a `Compendium.…` link leads to, or nil when it isn't imported.
    public func entryID(forLink link: String) -> String? {
        let parts = link.split(separator: ".", maxSplits: 4).map(String.init)
        guard parts.count == 5, parts[0] == "Compendium" else { return nil }
        // A link to a heading inside a journal page leads to the page.
        let target = parts[4].split(separator: "#").first.map(String.init) ?? parts[4]
        let pack = "\(parts[1]).\(parts[2])"
        return targets["\(pack).\(target)"] ?? targets["\(pack).\(target.lowercased())"]
    }

    public func name(of entryID: String) -> String? { names[entryID] }

    /// Lets links that name a renamed entry by Foundry's name still find it, and shows its new name where a link's
    /// label was that name (`label(_:of:)`).
    mutating func add(formerName: String, of document: SourceDocument) {
        let nameKey = "\(document.system.rawValue).\(document.pack.linkName).\(formerName.lowercased())"
        if targets[nameKey] == nil { targets[nameKey] = document.uuid }
        formerNames[document.uuid] = formerName
    }

    /// What a link to `entryID` reads: its own label, unless that is the name the importer replaced; else the
    /// entry's name.
    func label(_ label: String?, of entryID: String) -> String? {
        guard let label, label != formerNames[entryID] else { return names[entryID] }
        return label
    }

    /// Registers a journal page, linked as
    /// `Compendium.<system>.journals.JournalEntry.<journal>.JournalEntryPage.<page>`; its links lead to
    /// `target`, the page or the Details of the entry it belongs to.
    mutating func add(_ page: JournalPage, target: String? = nil) {
        let target = target ?? page.uuid
        targets["\(page.system.rawValue).journals.\(page.journalID).JournalEntryPage.\(page.pageID)"] = target
        names[target] = page.name
    }
}

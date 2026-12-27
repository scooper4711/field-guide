import Foundation

/// A labeled line of a deity's entry, such as "Edicts" and its text.
public struct StatLine: Codable, Equatable, Sendable {
    public var label: String
    public var text: String

    public init(label: String, text: String) {
        self.label = label
        self.text = text
    }
}

/// What a deity's Lore tab shows, read from the user's books: its stat lines and its write-up.
public struct DeityLore: Codable, Equatable, Sendable {
    /// The labels of the setting's stat lines, in the order they are shown. The rules lines (domains, divine font,
    /// favored weapon and the like) are on the entry's own page and are left out.
    public static let shownLabels = [
        "Title", "Areas of Concern", "Edicts", "Anathema", "Religious Symbol", "Sacred Animal", "Sacred Colors"
    ]

    public var statLines: [StatLine]
    /// The paragraphs of the write-up's introduction.
    public var paragraphs: [String]
    public var intercession: Intercession?
    /// Set when the intercession was written for the rules before the remaster, to say so under it.
    public var intercessionNote: String?

    public init(statLines: [StatLine] = [], paragraphs: [String] = [], intercession: Intercession? = nil,
                intercessionNote: String? = nil) {
        self.statLines = statLines
        self.paragraphs = paragraphs
        self.intercession = intercession
        self.intercessionNote = intercessionNote
    }

    public var isEmpty: Bool { statLines.isEmpty && paragraphs.isEmpty && intercession == nil }

    /// The stat lines the Lore tab shows, in its order.
    var shownLines: [StatLine] {
        Self.shownLabels.compactMap { label in statLines.first { $0.label == label } }
    }

    /// The lore as the Lore tab's HTML, laid out as an entry's page: the stat lines in the panel of an entry's
    /// details, a rule, then the write-up and the divine intercession.
    public var html: String {
        let text = paragraphs.map { "<p>\(escape($0))</p>" }.joined() + intercessionHTML
        let description = text.isEmpty ? "" : "<section class=\"description\">\(text)</section>"
        let lines = panel(of: shownLines)
        return lines + (lines.isEmpty || description.isEmpty ? "" : "<hr>") + description
    }

    private var intercessionHTML: String {
        guard let intercession else { return "" }
        let note = intercessionNote.map { "<p class=\"note\"><em>\(escape($0))</em></p>" } ?? ""
        return "<h3>Divine Intercession</h3>" + intercession.introduction.map { "<p>\(escape($0))</p>" }.joined()
            + panel(of: intercession.effects) + note
    }

    private func panel(of lines: [StatLine]) -> String {
        guard !lines.isEmpty else { return "" }
        let rows = lines.map { "<p><strong>\(escape($0.label))</strong> \(escape($0.text))</p>" }
        return "<section class=\"details\">\(rows.joined())</section>"
    }

    private func escape(_ text: String) -> String { HTMLText.escape(text) }

    /// The stat lines of `self`, with those `other` adds or replaces: a write-up's lines and a table's are merged so
    /// each label appears once.
    public func merging(statLinesOf other: DeityLore) -> DeityLore {
        var merged = self
        for line in other.statLines {
            if let index = merged.statLines.firstIndex(where: { $0.label == line.label }) {
                merged.statLines[index] = line
            } else {
                merged.statLines.append(line)
            }
        }
        return merged
    }
}

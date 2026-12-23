import CoreGraphics
import Foundation

/// The sizes a book about places sets each kind of line in. `place-styles.json` keeps them per book, measured in its
/// PDF by hand: apart from `sourcebooks.json`, which the survey writes anew.
///
/// Sizes tell the kinds apart, so a page whose fonts can't be matched still reads (`LineFonts`). The one font named is
/// that of the stat blocks' headings, which are as large as the prose's.
public struct PlaceStyle: Codable, Equatable, Sendable {
    /// A nation's title.
    public var title: Double
    /// A heading in the prose; in the margin, a sidebar's.
    public var section: Double
    /// A sidebar's heading.
    public var sidebar: Double
    /// A heading in a sidebar, such as a figure's name; pictures' captions look the same.
    public var part: Double
    /// The text, of the prose and of the sidebars.
    public var text: [Double]
    /// The font of a stat block's heading, which is as large as a section's.
    public var rulesFont: String

    public init(title: Double, section: Double, sidebar: Double, part: Double, text: [Double], rulesFont: String) {
        self.title = title
        self.section = section
        self.sidebar = sidebar
        self.part = part
        self.text = text
        self.rulesFont = rulesFont
    }

    /// The styles shipped with the app, by the book's title.
    public static let bundled: [String: PlaceStyle] = {
        let url = Bundle.module.url(forResource: "place-styles", withExtension: "json")
        return url.flatMap { try? JSONDecoder().decode([String: PlaceStyle].self, from: Data(contentsOf: $0)) } ?? [:]
    }()

    enum Kind {
        case title, section, sidebar, part, text
        /// A stat block's heading ("LAMP ITEM 1").
        case rules
    }

    /// What the line is, by its size; nil for one that is none of these, such as a map's label or a page's number.
    func kind(of line: TextLine) -> Kind? {
        guard let opening = line.runs.first(where: { $0.text.contains(where: \.isLetter) }) else { return nil }
        if text.contains(where: { Self.isSize($0, line.size) }) {
            // In small capitals, most of a heading is as small as the text; its first letter isn't.
            if Self.isSize(section, opening.size) { return .section }
            // A line all in capitals at the text's size is a picture's caption.
            return DetailsSectionReader.isCapitals(line) ? nil : .text
        }
        let headings: [(size: Double, kind: Kind)] = [
            (title, .title), (section, .section), (sidebar, .sidebar), (part, .part)
        ]
        guard let heading = headings.first(where: { Self.isSize($0.size, line.size) }) else { return nil }
        // By its text too: a page whose fonts can't be matched has other names.
        let isRules = heading.kind == .section && opening.font == rulesFont || Self.isRulesHeading(line.text)
        return isRules ? .rules : heading.kind
    }

    private static func isSize(_ size: Double, _ other: CGFloat) -> Bool { abs(other - size) < 0.2 }

    /// A stat block's heading ends in what it is and its level, in capitals.
    private static func isRulesHeading(_ text: String) -> Bool {
        text.range(of: #"\b(ITEM|FEAT|SPELL|FOCUS|CANTRIP|RITUAL|HAZARD|CREATURE) –?\d+\+?$|\bBACKGROUND$"#,
                   options: .regularExpression) != nil
    }
}

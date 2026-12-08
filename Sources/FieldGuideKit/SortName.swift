import Foundation

/// How names sort in lists: as if their opening quotes weren't there, so `"Lucky" Lanks` sorts under L rather than
/// above every other creature. The names themselves don't change.
public enum SortName {
    /// The quotes a name may open with: straight and curly, double and single.
    static let openingQuotes = "\"'“”‘’"

    /// `column` without its opening quotes, for an SQL `ORDER BY`.
    static func sql(_ column: String) -> String {
        "ltrim(\(column), '\(openingQuotes.replacingOccurrences(of: "'", with: "''"))')"
    }

    /// `name` as it sorts.
    public static func of(_ name: String) -> Substring {
        name.drop { openingQuotes.contains($0) }
    }

    /// Whether `first` sorts before `second`, by their names without opening quotes, as the Finder sorts.
    public static func precedes(_ first: String, _ second: String) -> Bool {
        of(first).localizedStandardCompare(of(second)) == .orderedAscending
    }
}

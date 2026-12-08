import Foundation

/// How names sort in lists: as if they had no quotation marks, so `"Lucky" Lanks` sorts among the L's rather than
/// above every other creature, and `'Zombie' Flesh Golem` among the Zombie Fs. An apostrophe inside a word goes too
/// ("287's Ghost" sorts as "287s Ghost"), as in Field Guide for Android. The names themselves don't change.
public enum SortName {
    /// Quotation marks: straight and curly, double and single.
    static let quotes = "\"'“”‘’"

    /// `column` without its quotation marks, for an SQL `ORDER BY`.
    static func sql(_ column: String) -> String {
        quotes.reduce(column) { expression, quote in
            let literal = quote == "'" ? "''" : String(quote)
            return "replace(\(expression), '\(literal)', '')"
        }
    }

    /// `name` as it sorts.
    public static func of(_ name: String) -> String {
        name.filter { !quotes.contains($0) }
    }

    /// Whether `first` sorts before `second`, by their names without quotation marks, as the Finder sorts.
    public static func precedes(_ first: String, _ second: String) -> Bool {
        of(first).localizedStandardCompare(of(second)) == .orderedAscending
    }
}

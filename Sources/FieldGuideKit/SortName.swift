import Foundation

/// How names sort in lists: as if they had no quotation marks, so `"Lucky" Lanks` sorts among the L's rather than
/// above every other creature, and `'Zombie' Flesh Golem` among the Zombie Fs. An apostrophe inside a word goes too
/// ("287's Ghost" sorts as "287s Ghost"), as in Field Guide for Android. The names themselves don't change.
public enum SortName {
    /// Quotation marks: straight and curly, double and single.
    static let quotes = "\"'“”‘’"
    private static let quoteScalars = Set(quotes.unicodeScalars)

    /// `column` without its quotation marks, for an SQL `ORDER BY`.
    static func sql(_ column: String) -> String {
        quotes.reduce(column) { expression, quote in
            let literal = quote == "'" ? "''" : String(quote)
            return "replace(\(expression), '\(literal)', '')"
        }
    }

    /// `name` as it sorts. Most names have no quote, so a look at their bytes returns them untouched: sorting
    /// thousands of entries calls this twice per comparison, on the main actor.
    public static func of(_ name: String) -> String {
        guard mayHaveQuote(name) else { return name }
        var kept = String.UnicodeScalarView()
        for scalar in name.unicodeScalars where !quoteScalars.contains(scalar) { kept.append(scalar) }
        return String(kept)
    }

    /// Whether `name` may hold a quotation mark: `"` and `'` are single bytes in UTF-8, and the four curly ones all
    /// begin E2 80.
    private static func mayHaveQuote(_ name: String) -> Bool {
        var previous: UInt8 = 0
        for byte in name.utf8 {
            if byte == 0x22 || byte == 0x27 || (previous == 0xE2 && byte == 0x80) { return true }
            previous = byte
        }
        return false
    }

    /// Whether `first` sorts before `second`, by their names without quotation marks, as the Finder sorts.
    public static func precedes(_ first: String, _ second: String) -> Bool {
        of(first).localizedStandardCompare(of(second)) == .orderedAscending
    }
}

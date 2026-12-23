import Foundation

/// What the user can do next to have a sourcebook read, as its row on the Sourcebooks screen shows it.
enum SourcebookStep: Equatable {
    /// It has been read.
    case processed
    /// Scrollkeeper downloads it.
    case download(sku: String)
    /// It is among Scrollkeeper's downloads, and only has to be read.
    case process
    /// The user owns it, but Scrollkeeper takes no links here.
    case downloadInScrollkeeper
    /// Paizo gives it away.
    case get(URL)
    case notOwned
    /// Whether the user owns it is unknown, without Scrollkeeper's list or a SKU to look the book up by.
    case addPDFs
}

extension ScrollkeeperLink {
    /// The next step for a book: through Scrollkeeper when the user owns it there, or from Paizo when it's free.
    func step(for row: SourcebookRow) -> SourcebookStep {
        if row.isRead { return .processed }
        if let sku = row.book.sku, let isDownloaded = owned[sku] {
            // Scrollkeeper for the Mac also hands over a book it has already downloaded.
            if isDownloaded, !answersRequests { return .process }
            return downloadsOnRequest ? .download(sku: sku) : .downloadInScrollkeeper
        }
        if let url = row.book.downloadURL { return .get(url) }
        return lacks(sku: row.book.sku) ? .notOwned : .addPDFs
    }
}

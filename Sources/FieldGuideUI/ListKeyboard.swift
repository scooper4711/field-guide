#if os(macOS)
import AppKit
import SwiftUI

/// Gives a new list the keyboard when the one it replaces had it, so that the arrow keys still move through the
/// entries, as after a sort. A search field keeps it when a search is cleared.
///
/// It asks AppKit, since `@FocusState` stays false in a window that isn't key, as in the tests.
@MainActor
final class ListKeyboard {
    private weak var table: NSTableView?
    private var newListGetsIt = false

    /// Asked while the old list is still in the window. When it has left already, since the list changed twice at
    /// once, the first answer stays.
    func listLeaves() {
        guard let table, let window = table.window else { return }
        newListGetsIt = window.firstResponder === table
    }

    func listShows(_ table: NSTableView) {
        self.table = table
        defer { newListGetsIt = false }
        // The window itself has it when nothing else took it in between.
        guard newListGetsIt, let window = table.window, window.firstResponder === window else { return }
        window.makeFirstResponder(table)
    }
}

extension View {
    /// Hands the keyboard on from the list this one replaces. Inside the `.id` that makes it a new one.
    func handsOnKeyboard(_ keyboard: ListKeyboard) -> some View {
        background(TableBehind(whenMade: keyboard.listLeaves, whenFound: keyboard.listShows))
    }
}
#endif

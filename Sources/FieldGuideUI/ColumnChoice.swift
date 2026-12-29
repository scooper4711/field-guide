import SwiftUI

/// Which of the split view's columns show: every one while no entry is chosen, so there is always something to
/// choose from (an iPad in portrait otherwise shows only the empty entry column); once one is chosen, the system's
/// layout again, unless the user had shown every column themselves. On the Mac, only the user shows and hides columns
/// after the launch.
struct ColumnChoice: Equatable {
    var visibility: NavigationSplitViewVisibility
    /// Whether no entry being chosen is what showed every column, so choosing one hands the layout back.
    private var showedForNoEntry: Bool
    /// Whether choosing an entry, or none, changes which columns show.
    private let followsSelection: Bool

    #if os(macOS)
    private static let followsSelectionHere = false
    #else
    private static let followsSelectionHere = true
    #endif

    /// Whether the sidebar with the categories is out of sight. The split view replaces `.automatic` with what it
    /// shows, also when an iPad is turned.
    var hidesSidebar: Bool { visibility == .doubleColumn || visibility == .detailOnly }

    init(selection: String?) {
        self.init(selection: selection, followsSelection: Self.followsSelectionHere)
    }

    init(selection: String?, followsSelection: Bool) {
        self.followsSelection = followsSelection
        visibility = selection == nil ? .all : .automatic
        showedForNoEntry = selection == nil
    }

    mutating func selectionChanged(to selection: String?) {
        guard followsSelection else { return }
        if selection == nil {
            showedForNoEntry = visibility != .all
            visibility = .all
        } else if showedForNoEntry {
            visibility = .automatic
            showedForNoEntry = false
        }
    }

    /// Shows every column again after the system hid some at launch, unless an entry has been chosen meanwhile.
    mutating func showEveryColumnAgain() {
        if showedForNoEntry { visibility = .all }
    }
}

extension View {
    /// Shows every column at launch on an iPad held upright too (#42, #276). The Mac shows them by itself.
    func keepingEveryColumnAtLaunch(_ columns: Binding<ColumnChoice>) -> some View {
        #if os(iOS)
        modifier(EveryColumnAtLaunch(columns: columns))
        #else
        self
        #endif
    }
}

#if os(iOS)
/// In a window taller than wide, the system answers a launch that asks for every column with the list and the entry
/// alone, a moment after the views are on screen. Asking again works only after that answer, which on the first launch
/// after an install took up to two seconds in a simulator.
private struct EveryColumnAtLaunch: ViewModifier {
    @Binding var columns: ColumnChoice
    @State private var isTall = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: Bool.self) { $0.size.height > $0.size.width } action: { isTall = $0 }
            .task {
                guard columns.visibility == .all, await systemHidesColumns() else { return }
                // The answer is still being carried out, which would swallow a change made at once.
                try? await Task.sleep(for: .milliseconds(100))
                columns.showEveryColumnAgain()
            }
    }

    /// Waits for the system's answer. A wide window may get none, and there it could be the user who hides the
    /// categories, so the wait is short: three seconds instead of fifteen.
    private func systemHidesColumns() async -> Bool {
        var tenths = 0
        while tenths < (isTall ? 150 : 30) {
            if columns.visibility != .all { return true }
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return false }
            tenths += 1
        }
        return false
    }
}
#endif

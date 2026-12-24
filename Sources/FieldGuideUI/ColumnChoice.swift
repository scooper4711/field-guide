import SwiftUI

/// Which of the split view's columns show: every one while no entry is chosen, so there is always something to
/// choose from (an iPad in portrait otherwise shows only the empty entry column); once one is chosen, the system's
/// layout again, unless the user had shown every column themselves.
struct ColumnChoice: Equatable {
    var visibility: NavigationSplitViewVisibility
    /// Whether no entry being chosen is what showed every column, so choosing one hands the layout back.
    private var showedForNoEntry: Bool

    init(selection: String?) {
        visibility = selection == nil ? .all : .automatic
        showedForNoEntry = selection == nil
    }

    mutating func selectionChanged(to selection: String?) {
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
    /// Shows every column on an iPad held upright too, where the system answers a launch that asks for them with the
    /// list and the entry alone, a moment after the views are on screen (#42). Asking again works only after that
    /// answer, which comes later on the first launch after an install (#276). Held sideways there is none, so the wait
    /// ends after three seconds, and it is over after one answer, so the user's own choice stays.
    func keepingEveryColumnAtLaunch(_ columns: Binding<ColumnChoice>) -> some View {
        task {
            guard columns.wrappedValue.visibility == .all else { return }
            for _ in 0..<30 where columns.wrappedValue.visibility == .all {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard columns.wrappedValue.visibility != .all else { return }
            // The answer is still being carried out, which would swallow a change made at once.
            try? await Task.sleep(for: .milliseconds(100))
            columns.wrappedValue.showEveryColumnAgain()
        }
    }
}

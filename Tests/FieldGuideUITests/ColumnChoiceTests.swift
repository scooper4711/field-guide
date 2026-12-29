import SwiftUI
import Testing
@testable import FieldGuideUI

@Suite("Showing every column while no entry is chosen")
struct ColumnChoiceTests {
    @Test("A launch with nothing chosen shows every column; one that opens an entry leaves the layout to the system")
    func launch() {
        #expect(ColumnChoice(selection: nil).visibility == .all)
        #expect(ColumnChoice(selection: "entry").visibility == .automatic)
    }

    @Test("On the Mac, the categories stay when the first entry is chosen, and stay hidden once the user hid them")
    func mac() {
        var columns = ColumnChoice(selection: nil)
        columns.selectionChanged(to: "entry")
        #expect(columns.visibility == .all)
        columns.visibility = .doubleColumn
        columns.selectionChanged(to: nil)
        columns.selectionChanged(to: "another")
        #expect(columns.visibility == .doubleColumn)
    }

    @Test("Choosing an entry hands the layout back to the system")
    func choosing() {
        var columns = ColumnChoice(selection: nil, followsSelection: true)
        columns.selectionChanged(to: "entry")
        #expect(columns.visibility == .automatic)
    }

    @Test("Clearing the entry shows every column again, and the next choice hands them back")
    func clearing() {
        var columns = ColumnChoice(selection: "entry", followsSelection: true)
        columns.visibility = .detailOnly
        columns.selectionChanged(to: nil)
        #expect(columns.visibility == .all)
        columns.selectionChanged(to: "another")
        #expect(columns.visibility == .automatic)
    }

    @Test("Every column the user showed stays shown when an entry is chosen")
    func usersChoice() {
        var columns = ColumnChoice(selection: "entry", followsSelection: true)
        columns.visibility = .all
        columns.selectionChanged(to: nil)
        columns.selectionChanged(to: "another")
        #expect(columns.visibility == .all)
    }

    @Test("Hiding columns with an entry open is left alone when another entry is chosen")
    func hidingWithAnEntry() {
        var columns = ColumnChoice(selection: nil, followsSelection: true)
        columns.selectionChanged(to: "entry")
        columns.visibility = .detailOnly
        columns.selectionChanged(to: "another")
        #expect(columns.visibility == .detailOnly)
    }

    @Test("The sidebar is hidden with the list and the entry, or the entry alone", arguments: [
        (NavigationSplitViewVisibility.all, false), (.doubleColumn, true), (.detailOnly, true)
    ])
    func hidingTheSidebar(visibility: NavigationSplitViewVisibility, isHidden: Bool) {
        var columns = ColumnChoice(selection: "entry", followsSelection: true)
        columns.visibility = visibility
        #expect(columns.hidesSidebar == isHidden)
    }

    @Test("Columns the system hid at launch show again, but not once an entry is chosen")
    func hiddenAtLaunch() {
        var columns = ColumnChoice(selection: nil, followsSelection: true)
        columns.visibility = .doubleColumn
        columns.showEveryColumnAgain()
        #expect(columns.visibility == .all)
        columns.selectionChanged(to: "entry")
        columns.visibility = .doubleColumn
        columns.showEveryColumnAgain()
        #expect(columns.visibility == .doubleColumn)
    }
}

import UIKit
import XCTest

extension XCUIApplication {
    var isOnPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    /// Opens a category's list from the categories, where an iPhone starts. An iPad launched with that category shows
    /// its list already.
    func openListOnPhone(of category: String) {
        guard isOnPhone else { return }
        XCTAssertTrue(cells.firstMatch.waitForExistence(timeout: 30), debugDescription)
        // On a small phone held sideways, a row far down doesn't exist until the list is scrolled near it.
        let row = buttons[category].firstMatch
        for _ in 0..<12 where !row.isHittable { scrollDown() }
        XCTAssertTrue(row.isHittable, debugDescription)
        row.tap()
    }

    /// A drag that starts above the search bar, which would keep it from the list, and rests before it lets go, so the
    /// list doesn't run on past a row.
    private func scrollDown() {
        let start = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        let end = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.3)
    }
}

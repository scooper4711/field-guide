import XCTest

extension XCUIApplication {
    /// Taps a link popover's Open once the popover has stopped growing. It opens at its loading height and grows
    /// upward when its page has laid out (images included), moving Open: a tap before then lands on the page. Open's
    /// identifier turns from `peek-open-loading` to `peek-open` once the page has laid out.
    func tapOpenWhenSettled(file: StaticString = #filePath, line: UInt = #line) {
        let open = buttons["peek-open"]
        XCTAssertTrue(open.waitForExistence(timeout: 30), "the popover's page never laid out", file: file, line: line)
        var last = open.frame
        for _ in 0..<40 {
            Thread.sleep(forTimeInterval: 0.5)
            if open.frame == last { break }
            last = open.frame
        }
        open.tap()
        XCTAssertTrue(open.waitForNonExistence(timeout: 10), "the popover stayed after Open", file: file, line: line)
    }
}

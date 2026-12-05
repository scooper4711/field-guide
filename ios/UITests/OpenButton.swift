import XCTest

extension XCUIElement {
    /// Taps a link popover's Open once the popover has stopped growing. It opens at its loading height, with its
    /// spinner (`peek-loading`), and grows upward when its page has laid out (images included), moving Open: a tap
    /// before then lands on the page.
    func tapWhenSettled(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(waitForExistence(timeout: 10), "\(self) never showed", file: file, line: line)
        let loading = app.descendants(matching: .any)["peek-loading"]
        XCTAssertTrue(loading.waitForNonExistence(timeout: 20), "the popover's page never laid out", file: file,
                      line: line)
        var last = frame
        for _ in 0..<40 {
            Thread.sleep(forTimeInterval: 0.5)
            if frame == last { break }
            last = frame
        }
        tap()
        XCTAssertTrue(waitForNonExistence(timeout: 10), "\(self) stayed after the tap", file: file, line: line)
    }
}

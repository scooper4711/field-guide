import CoreGraphics
@testable import FieldGuideUI
import Foundation
import Testing
import WebKit

struct PageContentTests {
    private let lore = PageContent(id: "sarenrae lore", body: "old")

    @Test func newTextForTheSamePageKeepsIt() {
        #expect(PageContent(id: "sarenrae lore", body: "new").isSamePage(as: lore))
    }

    @Test func anotherTabOrHeadingIsAnotherPage() {
        #expect(!PageContent(id: "sarenrae overview", body: "new").isSamePage(as: lore))
        #expect(!PageContent(id: "sarenrae lore", body: "new", anchor: "edicts").isSamePage(as: lore))
    }

    @Test func aPageWithoutAnIDIsAlwaysAnother() {
        #expect(!PageContent(id: nil, body: "new").isSamePage(as: PageContent(id: nil, body: "old")))
    }
}

/// Real pages in a web view, 400 points high.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1)),
       .enabled(if: CGSessionCopyCurrentDictionary() != nil, "A web view needs a desktop session"))
struct PagePlaceTests {
    private let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
    private let coordinator = EntryWebView.Coordinator { _ in }

    @Test func newTextAboveKeepsTheLineOnScreen() async throws {
        try await open(paragraphs(0..<60))
        let top = try await scroll(to: "Line 30")
        try await update(to: "<p>Added</p><p>Added too</p>" + paragraphs(0..<60))
        #expect(try await abs(self.top(of: "Line 30") - top) <= 1)
    }

    @Test func aChangedLineHandsThePlaceToTheNextOne() async throws {
        try await open(paragraphs(0..<60))
        _ = try await scroll(to: "Line 30")
        let next = try await top(of: "Line 31")
        try await update(to: "<p>Added</p>" + paragraphs(0..<30) + "<p>Changed</p>" + paragraphs(31..<60))
        #expect(try await abs(top(of: "Line 31") - next) <= 1)
    }

    @Test func whollyNewTextStaysScrolledAsFar() async throws {
        try await open(paragraphs(0..<60))
        _ = try await scroll(to: "Line 30")
        let before = try await scrolled()
        try await update(to: paragraphs(100..<160))
        #expect(try await scrolled() == before)
    }

    @Test func aPageAtItsTopStaysThere() async throws {
        try await open(paragraphs(0..<60))
        try await update(to: "<p>Added</p>" + paragraphs(0..<60))
        #expect(try await scrolled() == 0)
    }

    @Test func theLastOfTwoTextsInARowStaysAndKeepsThePlace() async throws {
        try await open(paragraphs(0..<60))
        let top = try await scroll(to: "Line 30")
        coordinator.show(PageContent(id: "page", body: "<p>First</p>" + paragraphs(0..<60)), in: webView)
        try await update(to: "<p>Second</p><p>Second too</p>" + paragraphs(0..<60))
        #expect(try await abs(self.top(of: "Line 30") - top) <= 1)
        #expect(try await run("return find(text) === undefined", "First") as? Bool == true)
    }

    @Test func aPageAskedForRightAfterNewTextWins() async throws {
        try await open(paragraphs(0..<60))
        coordinator.show(PageContent(id: "page", body: "<p>Late</p>"), in: webView)
        try await show(PageContent(id: "other", body: paragraphs(100..<160)), untilThereIs: "Line 159")
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        #expect(try await run("return find(text) === undefined", "Late") as? Bool == true)
        #expect(try await run("return find(text) !== undefined", "Line 159") as? Bool == true)
    }

    @Test func aNewStyleShowsItsColorsAndKeepsThePlace() async throws {
        try await open("<style>p { color: rgb(1, 2, 3) }</style>" + paragraphs(0..<60))
        let top = try await scroll(to: "Line 30")
        try await update(to: "<style>p { color: rgb(4, 5, 6) }</style>" + paragraphs(0..<60))
        #expect(try await run("return getComputedStyle(find(text)).color", "Line 30") as? String == "rgb(4, 5, 6)")
        #expect(try await abs(self.top(of: "Line 30") - top) <= 1)
    }

    @Test func anotherPageOpensAtItsTop() async throws {
        try await open(paragraphs(0..<60))
        _ = try await scroll(to: "Line 30")
        try await show(PageContent(id: "other", body: paragraphs(0..<61)), untilThereIs: "Line 60")
        #expect(try await scrolled() == 0)
    }

    private func paragraphs(_ numbers: Range<Int>) -> String {
        numbers.map { "<p>Line \($0)</p>" }.joined()
    }

    private func open(_ body: String) async throws {
        webView.navigationDelegate = coordinator
        try await show(PageContent(id: "page", body: body + "<p>Opened</p>"), untilThereIs: "Opened")
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
    }

    private func update(to body: String) async throws {
        try await show(PageContent(id: "page", body: body + "<p>Updated</p>"), untilThereIs: "Updated")
    }

    private func show(_ content: PageContent, untilThereIs text: String) async throws {
        coordinator.show(content, in: webView)
        while try await !(run("return find(text) !== undefined", text) as? Bool ?? false) {
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    private func scroll(to text: String) async throws -> Double {
        _ = try await run("find(text).scrollIntoView()", text)
        return try await top(of: text)
    }

    private func top(of text: String) async throws -> Double {
        try #require(await run("return find(text).getBoundingClientRect().top", text) as? Double)
    }

    private func scrolled() async throws -> Double {
        try #require(await run("return scrollY", "") as? Double)
    }

    private func run(_ script: String, _ text: String) async throws -> Any? {
        let find = "const find = text => [...document.querySelectorAll('p')].find(p => p.textContent === text);"
        return try await webView.callAsyncJavaScript(find + script, arguments: ["text": text], contentWorld: .page)
    }
}

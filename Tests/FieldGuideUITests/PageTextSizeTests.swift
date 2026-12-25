@testable import FieldGuideUI
import Testing
import WebKit

struct PageTextSizeTests {
    @Test func theNormalSizeLeavesThePageAsTheStylesheetHasIt() {
        #expect(PageTextSize.style(percent: 100).isEmpty)
        #expect(PageTextSize.style(for: .large).isEmpty)
    }

    @Test func anotherSizeSetsTheStylesheetsScale() {
        #expect(PageTextSize.style(percent: 200).contains(":root{--text-scale:calc(200 / 100)}"))
    }
}

@MainActor
@Suite(.timeLimit(.minutes(1)),
       .enabled(if: CGSessionCopyCurrentDictionary() != nil, "A web view needs a desktop session"))
struct PageTextSizeOnAPageTests {
    private let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 280, height: 400))

    @Test(arguments: [("p", 17.0), ("h1", 26), ("h2", 20), (".trait", 13), (".source", 14)])
    func anotherSizeScalesThePagesText(element: String, size: Double) async throws {
        let page = "<header class=\"entry-header\"><div><h1>Fear</h1></div></header><p>Text</p>"
            + "<span class=\"trait\">Mental</span><div class=\"description\"><h2>More</h2></div>"
            + "<p class=\"source\">Player Core</p>"
        let fontSize = "parseFloat(getComputedStyle(document.querySelector('\(element)')).fontSize)"
        try await load(page, style: "")
        #expect(try await number(fontSize) == size)
        try await load(page, style: PageTextSize.style(percent: 200))
        #expect(try await number(fontSize) == 2 * size)
    }

    @Test func aWordWiderThanThePageBreaks() async throws {
        let page = "<p>\(String(repeating: "Requirements", count: 6))</p>"
        try await load(page, style: "")
        #expect(try await overflow() > 0)
        try await load(page, style: PageTextSize.style(percent: 310))
        #expect(try await overflow() == 0)
    }

    @Test(arguments: [("Frightened", true), ("Off-Guard and Prone", false)])
    func aTitleGoesUnderTheArtOnlyWhenAWordDoesntFitBesideIt(title: String, isUnder: Bool) async throws {
        let header = "<header class=\"entry-header\"><img style=\"width:100px;height:100px;flex:none\">"
            + "<div><h1>\(title)</h1></div></header>"
        try await load(header, style: PageTextSize.style(percent: 120))
        let below = "document.querySelector('h1').getBoundingClientRect().top"
            + " - document.querySelector('img').getBoundingClientRect().bottom"
        #expect(try await (number(below) >= 0) == isUnder)
        #expect(try await overflow() == 0)
    }

    private func load(_ body: String, style: String) async throws {
        let stylesheet = try String(contentsOf: #require(EntryWebView.stylesheet), encoding: .utf8)
        webView.loadHTMLString(PageTemplate.document(body: "<style>\(stylesheet)\(style)</style>\(body)"), baseURL: nil)
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
    }

    /// How far the page reaches past the web view's side.
    private func overflow() async throws -> Double {
        try await number("document.documentElement.scrollWidth - document.documentElement.clientWidth")
    }

    private func number(_ expression: String) async throws -> Double {
        try #require(await webView.callAsyncJavaScript("return \(expression)", contentWorld: .page) as? Double)
    }
}

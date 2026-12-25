import AppKit
@testable import FieldGuideUI
import Foundation
import Testing
import WebKit

struct LatePicturesMarkupTests {
    @Test(arguments: ["creature/goblin", "item/pf2e/Rope?fallback=rope.webp"])
    func artWaitsForTheText(path: String) {
        let page = PageTemplate.document(body: "<img class=\"art\" src=\"fieldguide:///images/\(path)\">")
        #expect(page.contains("<img class=\"art\" loading=\"lazy\" src=\"fieldguide:///images/\(path)\">"))
    }

    @Test func aPictureInTheAppComesWithTheText() {
        let body = "<img class=\"art\" src=\"fieldguide:///images/rexard/spell.webp\">"
        #expect(LatePictures.afterText(in: body) == body)
    }
}

/// Real pages in a web view, 400 points high, whose art comes when the test says so.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1)),
       .enabled(if: CGSessionCopyCurrentDictionary() != nil, "A web view needs a desktop session"))
struct LatePicturesTests {
    private let art = HeldArt()
    private let webView: WKWebView

    init() {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(art, forURLScheme: "fieldguide")
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 300, height: 400), configuration: configuration)
    }

    @Test func aPageIsLoadedBeforeItsArt() async throws {
        try await open()
        #expect(art.isAskedFor)
        #expect(try await number("document.querySelector('img').naturalHeight") == 0)
    }

    @Test(arguments: [true, false])
    func artThatComesLateKeepsTheLineOnScreen(webKitKeepsThePlace: Bool) async throws {
        if !webKitKeepsThePlace { behaveLikeAnOlderWebKit() }
        try await open()
        let top = try await number("(line(30).scrollIntoView(), line(30).getBoundingClientRect().top)")
        let headerHeight = try await number("header.offsetHeight")
        try await sendArt()
        #expect(try await number("header.offsetHeight") > headerHeight + 100)
        #expect(try await abs(number("line(30).getBoundingClientRect().top") - top) <= 1)
    }

    @Test func aPageAtItsTopStaysThere() async throws {
        try await open()
        try await sendArt()
        #expect(try await number("scrollY") == 0)
    }

    @Test func artThatNeverComesLeavesNoGap() async throws {
        try await open()
        let top = try await number("(line(30).scrollIntoView(), line(30).getBoundingClientRect().top)")
        art.fail()
        while try await number("document.images.length") > 0 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(try await abs(number("line(30).getBoundingClientRect().top") - top) <= 1)
        #expect(try await number("document.querySelector('h1').offsetLeft - header.offsetLeft") == 0)
    }

    @Test(arguments: ["creature/goblin", "item/pf2e/Rope%3Ffallback=rope.webp"], [true, false])
    func artThatComesLateKeepsTheHeadingThePageOpenedAt(path: String, webKitKeepsThePlace: Bool) async throws {
        if !webKitKeepsThePlace { behaveLikeAnOlderWebKit() }
        try await load(art: path, anchor: "line5")
        let top = try await number("line(5).getBoundingClientRect().top")
        #expect(try await number("scrollY") > 0)
        try await waitForTheRequest()
        try await sendArt()
        #expect(try await abs(number("line(5).getBoundingClientRect().top") - top) <= 1)
    }

    /// Without scroll anchoring, as before WebKit had it, so the page's own script keeps the place.
    private func behaveLikeAnOlderWebKit() {
        let source = """
            CSS.supports = () => false;
            document.documentElement.style.overflowAnchor = "none";
            """
        webView.configuration.userContentController.addUserScript(
            WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    private func open() async throws {
        try await load()
        try await waitForTheRequest()
    }

    /// Opens the page; art far above `anchor` isn't asked for until the reader comes near it.
    private func load(art path: String = "creature/goblin", anchor: String = "") async throws {
        let lines = (0..<60).map { "<p id=\"line\($0)\">Line \($0)</p>" }.joined()
        let header = "<header class=\"entry-header\"><img class=\"art\" src=\"fieldguide:///images/\(path)\""
            + " alt=\"\" onerror=\"this.remove()\">"
            + "<h1>Goblin</h1></header>"
        webView.loadHTMLString(PageTemplate.document(body: header + lines, anchor: anchor),
                               baseURL: URL(string: "fieldguide:///"))
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
    }

    private func waitForTheRequest() async throws {
        while !art.isAskedFor { try await Task.sleep(for: .milliseconds(20)) }
    }

    private func sendArt() async throws {
        try art.send()
        while try await number("document.querySelector('img').naturalHeight") == 0 {
            try await Task.sleep(for: .milliseconds(20))
        }
        // The load event follows the picture.
        _ = try await webView.callAsyncJavaScript("await new Promise(done => setTimeout(done, 100))",
                                                  contentWorld: .page)
    }

    private func number(_ expression: String) async throws -> Double {
        let script = """
            const header = document.querySelector("header"), line = number => document.getElementById("line" + number);
            return \(expression);
            """
        return try #require(await webView.callAsyncJavaScript(script, contentWorld: .page) as? Double)
    }
}

/// Holds a page's art back until `send()`; the stylesheet comes at once.
@MainActor
private final class HeldArt: NSObject, WKURLSchemeHandler {
    private var waiting: (any WKURLSchemeTask)?
    var isAskedFor: Bool { waiting != nil }

    func webView(_: WKWebView, start task: any WKURLSchemeTask) {
        let path = task.request.url?.path ?? ""
        if [ResourceSchemeHandler.creaturePrefix, ResourceSchemeHandler.itemPrefix].contains(where: path.hasPrefix) {
            waiting = task
        } else {
            let style = EntryWebView.stylesheet.flatMap { try? Data(contentsOf: $0) } ?? Data()
            answer(task, with: style, mimeType: "text/css")
        }
    }

    func webView(_: WKWebView, stop _: any WKURLSchemeTask) {
        waiting = nil
    }

    /// A picture 100 points wide and 200 high.
    func send() throws {
        let picture = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 100, pixelsHigh: 200, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let png = try #require(picture.representation(using: .png, properties: [:]))
        answer(try #require(waiting), with: png, mimeType: "image/png")
    }

    func fail() {
        waiting?.didFailWithError(URLError(.fileDoesNotExist))
    }

    private func answer(_ task: any WKURLSchemeTask, with body: Data, mimeType: String) {
        guard let url = task.request.url else { return }
        task.didReceive(URLResponse(url: url, mimeType: mimeType, expectedContentLength: body.count,
                                    textEncodingName: nil))
        task.didReceive(body)
        task.didFinish()
    }
}

import FieldGuideKit
import Foundation
import SwiftUI
import Testing
@testable import FieldGuideUI

@Suite("Links from a page")
@MainActor
struct PageLinkTests {
    @Test("Entry links open the entry, Details links its Details, trait links the trait", arguments: [
        ("entry:Compendium.pf2e.classes.Item.fi1", PageLink.entry("Compendium.pf2e.classes.Item.fi1")),
        ("entry:Compendium.pf2e.classes.Item.fi1#details", .entry("Compendium.pf2e.classes.Item.fi1", .details)),
        ("entry:lorespire.pf2e.popguide._.Boons#Achievement-Points",
         .entry("lorespire.pf2e.popguide._.Boons", anchor: "Achievement-Points")),
        ("entry:lorespire.pf2e.a%27b#x%20y", .entry("lorespire.pf2e.a'b", anchor: "x y")),
        ("trait:fire", .trait("fire", .pathfinder))
    ])
    func pageLinks(url: String, link: PageLink) throws {
        #expect(PageView.destination(for: try #require(URL(string: url)), system: .pathfinder) == .page(link))
    }

    @Test("Web and mail links open in the browser", arguments: [
        "https://paizo.com/community/communityuse", "http://example.com/page", "HTTPS://example.com",
        "mailto:someone@example.com"
    ])
    func browserLinks(url: String) throws {
        let link = try #require(URL(string: url))
        #expect(PageView.destination(for: link, system: .pathfinder) == .browser(link))
    }

    @Test("Other schemes are ignored", arguments: ["javascript:alert(1)", "file:///etc/hosts", "fieldguide:///x"])
    func ignoredLinks(url: String) throws {
        #expect(PageView.destination(for: try #require(URL(string: url)), system: .pathfinder) == .ignored)
    }

    @Test("The tabs read as Overview, Details and Lore")
    func tabTitles() {
        #expect(EntryTab.allCases.map(\.title) == ["Overview", "Details", "Lore"])
    }
}

struct PageAnchorTests {
    @Test("A link to a heading of the page scrolls in the web view; other links go to the app", arguments: [
        ("fieldguide:///#Hireling", true), ("fieldguide:#Top", true), ("fieldguide:///images/a.png#x", false),
        ("fieldguide:///", false), ("entry:lorespire.pf2e.popguide._.Boons", false), ("https://paizo.com/#a", false)
    ])
    func anchor(link: String, isAnchor: Bool) throws {
        #expect(PageTemplate.isAnchor(try #require(URL(string: link))) == isAnchor)
    }

    @Test("A page opened at a heading scrolls to it once loaded, its id kept out of the script's syntax")
    func scrolling() {
        #expect(!PageTemplate.document(body: "<p>x</p>").contains("<script>"))
        let page = PageTemplate.document(body: "<h2 id=\"A-b\">A</h2>", anchor: "A-b")
        #expect(page.contains("getElementById(decodeURIComponent(\"A%2Db\"))?.scrollIntoView()"))
        #expect(PageTemplate.scrolling(to: "\"); alert(1); (\"").contains("%22%29%3B%20alert%281%29"))
    }
}

struct LinkPeekTests {
    @Test("The click script's message reads as the link and its place; anything else is ignored")
    func message() throws {
        let peek = try #require(LinkPeek(message: ["href": "entry:a.b", "x": 1.0, "y": 2.0, "w": 3.0, "h": 4.0]))
        #expect(peek.url.absoluteString == "entry:a.b" && peek.rect == CGRect(x: 1, y: 2, width: 3, height: 4))
        #expect(LinkPeek(message: ["href": "entry:a.b"]) == nil)
        #expect(LinkPeek(message: "entry:a.b") == nil)
    }

    /// A link's popover opens toward the larger part of the page: below a link in its upper half, above one in its
    /// lower half (#171).
    @Test func aPopoverOpensTowardTheLargerPartOfThePage() {
        let link = PageLink.trait("fire", .pathfinder)
        #expect(Peek(link: link, rect: CGRect(x: 0, y: 100, width: 50, height: 20), pageHeight: 800).opensBelow)
        #expect(!Peek(link: link, rect: CGRect(x: 0, y: 600, width: 50, height: 20), pageHeight: 800).opensBelow)
    }
}

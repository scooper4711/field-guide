import CoreGraphics
@testable import FieldGuideUI
import Foundation
import SwiftUI
import Testing
import WebKit

/// The taps a page reports, from made-up touches and clicks in a real web view.
@MainActor
@Suite(.timeLimit(.minutes(1)),
       .enabled(if: CGSessionCopyCurrentDictionary() != nil, "A web view needs a desktop session"))
struct PagePointerTests {
    private static let touch = "await press('touch'); await lift('touch');"

    @Test("A touch counts once, however late its click comes", arguments: [0, 1300])
    func aTouchCountsOnce(delay: Int) async throws {
        #expect(try await taps(from: Self.touch + "await wait(\(delay)); await click();") == 1)
    }

    @Test func twoQuickTouchesCountTwice() async throws {
        #expect(try await taps(from: Self.touch + "await click();" + Self.touch + "await click();") == 2)
    }

    @Test func theClicksOfTwoTouchesMayComeAfterBoth() async throws {
        #expect(try await taps(from: Self.touch + Self.touch + "await wait(1300); await click(); await click();") == 2)
    }

    @Test func aLateClickDuringTheNextTouchDoesNotCount() async throws {
        let late = "await wait(1300); await press('touch'); await click(); await lift('touch'); await click();"
        #expect(try await taps(from: Self.touch + late) == 2)
    }

    @Test func aTouchTooLongToCountLeavesItToItsClick() async throws {
        #expect(try await taps(from: "await press('touch'); await wait(700); await lift('touch'); await click();") == 1)
    }

    @Test func aMousesClickCountsAfterATouch() async throws {
        let mouse = "await press('mouse'); await lift('mouse'); await click();"
        #expect(try await taps(from: Self.touch + "await click(); await wait(1300);" + mouse) == 2)
    }

    @Test func aMousesClickCountsWithoutATouchBefore() async throws {
        #expect(try await taps(from: "await press('mouse'); await lift('mouse'); await click();") == 1)
    }

    @Test("A page says once that its text is there")
    func saysThatItOpened() async throws {
        var opened = 0
        _ = try await taps(from: "", opened: { opened += 1 })
        #expect(opened == 1)
    }

    @Test("The battle card button's hint shows once a page, and ends")
    func hintShowsOnce() async {
        var hint = CardButtonHint.waiting
        let binding = Binding(get: { hint }, set: { hint = $0 })
        await binding.end(after: .zero)
        #expect(hint == .waiting)
        hint.pageOpened()
        #expect(hint == .showing)
        await binding.end(after: .zero)
        #expect(hint == .over)
        hint.pageOpened()
        #expect(hint == .over)
    }

    @Test("A page covered during the hint shows it again")
    func hintOfACoveredPage() async {
        var hint = CardButtonHint.showing
        let binding = Binding(get: { hint }, set: { hint = $0 })
        let showing = Task { await binding.end(after: .seconds(600)) }
        showing.cancel()
        await showing.value
        #expect(hint == .showing)
    }

    /// Runs `events` on a page's text and answers how many taps the page reported.
    private func taps(from events: String, opened: @escaping @MainActor () -> Void = {}) async throws -> Int {
        var taps = 0
        let coordinator = EntryWebView.Coordinator { _ in }
        coordinator.pointer = PagePointer(tapped: { taps += 1 }, hoversCorner: { _ in }, opened: opened)
        let configuration = WKWebViewConfiguration()
        PagePointer.install(in: configuration.userContentController, handler: WeakHandler(coordinator))
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 300, height: 400), configuration: configuration)
        webView.loadHTMLString("<p>Text</p>", baseURL: nil)
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        _ = try await webView.callAsyncJavaScript(Self.hands + events, arguments: [:], contentWorld: .page)
        // The page's messages come in order, so this one's answer comes after its taps.
        _ = try await webView.callAsyncJavaScript("return 1", arguments: [:], contentWorld: .page)
        return taps
    }

    private static let hands = """
        const text = document.querySelector("p");
        const at = {bubbles: true, clientX: 20, clientY: 20};
        const press = async kind => text.dispatchEvent(new PointerEvent("pointerdown", {...at, pointerType: kind}));
        const lift = async kind => text.dispatchEvent(new PointerEvent("pointerup", {...at, pointerType: kind}));
        const click = async () => text.dispatchEvent(new MouseEvent("click", at));
        const wait = time => new Promise(done => setTimeout(done, time));

        """
}

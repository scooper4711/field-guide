import SwiftUI
import WebKit

/// What a page's web view tells the controls drawn over it: that its text is there, a tap (or click) on the page that
/// isn't on a link and doesn't scroll, and whether a mouse or trackpad pointer is over its lower right corner, where
/// the creature page's battle card button sits.
struct PagePointer {
    static let tapHandler = "pageTap"
    static let cornerHandler = "pageCorner"
    static let openedHandler = "pageOpened"
    /// How far the lower right corner reaches from the page's right and bottom edges, in points.
    static let cornerSize = 120

    /// Ignores the pointer: for a page with nothing drawn over it.
    static let none = PagePointer(tapped: {}, hoversCorner: { _ in })

    let tapped: @MainActor () -> Void
    let hoversCorner: @MainActor (Bool) -> Void
    var opened: @MainActor () -> Void = {}

    /// A tap is a touch or pen down and up within 10 points and half a second, off a link; a scroll cancels it. A
    /// mouse's is its click, off a link and not ending a text selection, the event the link popovers' listener relies
    /// on too (checked on the Mac 2026-12-05).
    private static let script = """
        const tap = () => webkit.messageHandlers.\(tapHandler).postMessage(true);
        let down = null;
        let touchCounted = false;
        addEventListener("pointerdown", e => {
          const isMouse = e.pointerType === "mouse";
          down = isMouse ? null : {x: e.clientX, y: e.clientY, t: e.timeStamp};
          if (isMouse) touchCounted = false;
        }, true);
        addEventListener("pointercancel", () => { down = null; }, true);
        addEventListener("pointerup", e => {
          const start = down; down = null;
          if (!start) return;
          const isTap = Math.hypot(e.clientX - start.x, e.clientY - start.y) <= 10 && e.timeStamp - start.t <= 500;
          touchCounted = isTap && !e.target.closest("a");
          if (touchCounted) tap();
        }, true);
        addEventListener("click", e => {
          // A touch's click follows its pointer up, which counted already: seconds later when the app is busy. So a
          // click that has no pointer event, from assistive technology or Return, is ignored after a counted touch.
          if (touchCounted || e.button !== 0 || e.target.closest("a")) return;
          if (!getSelection().isCollapsed) return;
          tap();
        }, true);
        // A new document starts out of the corner, whatever the last one said.
        let inCorner = false;
        webkit.messageHandlers.\(cornerHandler).postMessage(false);
        const corner = value => {
          if (value === inCorner) return;
          inCorner = value;
          webkit.messageHandlers.\(cornerHandler).postMessage(value);
        };
        addEventListener("pointermove", e => {
          if (e.pointerType !== "mouse") return;
          corner(e.clientX > innerWidth - \(cornerSize) && e.clientY > innerHeight - \(cornerSize));
        });
        document.documentElement.addEventListener("mouseleave", () => corner(false));
        webkit.messageHandlers.\(openedHandler).postMessage(true);
        """

    @MainActor
    static func install(in controller: WKUserContentController, handler: any WKScriptMessageHandler) {
        controller.add(handler, name: tapHandler)
        controller.add(handler, name: cornerHandler)
        controller.add(handler, name: openedHandler)
        controller.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
    }

    /// Hands a message from the page's script to `tapped`, `hoversCorner` or `opened`; false when it came from
    /// elsewhere.
    @MainActor
    func receive(_ message: WKScriptMessage) -> Bool {
        switch message.name {
        case Self.tapHandler: tapped()
        case Self.cornerHandler: hoversCorner(message.body as? Bool ?? false)
        case Self.openedHandler: opened()
        default: return false
        }
        return true
    }
}

extension EnvironmentValues {
    /// Set by controls drawn over a page (`CreaturePageBar`); a page with none ignores its pointer.
    @Entry var pagePointer = PagePointer.none
}

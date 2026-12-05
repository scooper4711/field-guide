import SwiftUI
import WebKit

/// What a page's web view tells the controls drawn over it: a tap (or click) on the page that isn't on a link and
/// doesn't scroll, and whether a mouse or trackpad pointer is over its lower right corner, where the creature page's
/// battle card button sits.
struct PagePointer {
    static let tapHandler = "pageTap"
    static let cornerHandler = "pageCorner"
    /// How far the lower right corner reaches from the page's right and bottom edges, in points.
    static let cornerSize = 120

    /// Ignores the pointer: for a page with nothing drawn over it.
    static let none = PagePointer(tapped: {}, hoversCorner: { _ in })

    let tapped: @MainActor () -> Void
    let hoversCorner: @MainActor (Bool) -> Void

    /// A pointer down and up within 10 points and half a second, off a link, is a tap; a scroll cancels it.
    private static let script = """
        let down = null;
        addEventListener("pointerdown", e => { down = {x: e.clientX, y: e.clientY, t: e.timeStamp}; }, true);
        addEventListener("pointercancel", () => { down = null; }, true);
        addEventListener("pointerup", e => {
          const start = down; down = null;
          if (!start || e.button !== 0 || e.target.closest("a")) return;
          if (Math.hypot(e.clientX - start.x, e.clientY - start.y) > 10 || e.timeStamp - start.t > 500) return;
          webkit.messageHandlers.\(tapHandler).postMessage(true);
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
        """

    @MainActor
    static func install(in controller: WKUserContentController, handler: any WKScriptMessageHandler) {
        controller.add(handler, name: tapHandler)
        controller.add(handler, name: cornerHandler)
        controller.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
    }

    /// Hands a message from the page's script to `tapped` or `hoversCorner`; false when it came from elsewhere.
    @MainActor
    func receive(_ message: WKScriptMessage) -> Bool {
        switch message.name {
        case Self.tapHandler: tapped()
        case Self.cornerHandler: hoversCorner(message.body as? Bool ?? false)
        default: return false
        }
        return true
    }
}

extension EnvironmentValues {
    /// Set by controls drawn over a page (`CreaturePageBar`); a page with none ignores its pointer.
    @Entry var pagePointer = PagePointer.none
}

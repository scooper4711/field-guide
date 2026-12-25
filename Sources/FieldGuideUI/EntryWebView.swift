import FieldGuideKit
import SwiftUI
import WebKit

/// Shows an entry page's HTML with the app's stylesheet. Images, fonts and the stylesheet come through the
/// `fieldguide:` scheme; every link the user taps is handed to `onLink` instead of loading, except a link to a
/// heading on the page, which scrolls to it. The page opens scrolled to the heading `anchor` names, if any.
@MainActor
struct EntryWebView {
    /// The app's stylesheet for every page, `entry.css`.
    nonisolated static let stylesheet = Bundle.module.url(forResource: "entry", withExtension: "css")

    let html: String
    let data: DataLocation
    let pdfArt: ArtModel
    var anchor = ""
    /// Which page this is, such as an entry's Lore: new text for the same one keeps the reader's place. Nil loads
    /// every new text from the top.
    var pageID: String?
    /// The painted skin's stylesheet, after the app's; nil shows the page as the app's stylesheet has it.
    var style: String?
    /// When set, in-app links report where they were tapped, for a popover, instead of following.
    var onPeek: ((URL, CGRect) -> Void)?
    /// The page's content height once laid out, for sizing a popover.
    var onHeight: ((CGFloat) -> Void)?
    let onLink: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLink: onLink) }

    func makeWebView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        LinkPeek.install(in: configuration.userContentController, coordinator: context.coordinator,
                         peeks: onPeek != nil, measures: onHeight != nil)
        PagePointer.install(in: configuration.userContentController, handler: WeakHandler(context.coordinator))
        configuration.setURLSchemeHandler(ResourceSchemeHandler(data: data, pdfArt: pdfArt),
                                          forURLScheme: "fieldguide")
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        #if os(iOS)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        #else
        webView.setValue(false, forKey: "drawsBackground")
        #endif
        return webView
    }

    func update(_ webView: WKWebView, context: Context) {
        context.coordinator.onLink = onLink
        context.coordinator.onPeek = onPeek
        context.coordinator.onHeight = onHeight
        context.coordinator.pointer = context.environment.pagePointer
        // A new style or text size alone is a new body too.
        let styles = (style ?? "") + PageTextSize.style(for: context.environment.dynamicTypeSize)
        let body = (styles.isEmpty ? "" : "<style>\(styles)</style>") + html
        context.coordinator.show(PageContent(id: pageID, body: body, anchor: anchor), in: webView)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var onLink: (URL) -> Void
        var onPeek: ((URL, CGRect) -> Void)?
        var onHeight: ((CGFloat) -> Void)?
        var pointer = EnvironmentValues().pagePointer
        private var content: PageContent?
        /// The load on its way; nil once the page is there.
        private var loading: WKNavigation?

        func userContentController(_: WKUserContentController, didReceive message: WKScriptMessage) {
            if pointer.receive(message) { return }
            if message.name == LinkPeek.peekHandler, let peek = LinkPeek(message: message.body) {
                onPeek?(peek.url, peek.rect)
            } else if message.name == LinkPeek.heightHandler, let height = message.body as? Double {
                onHeight?(CGFloat(height))
            }
        }

        init(onLink: @escaping (URL) -> Void) {
            self.onLink = onLink
        }

        /// Loads `new`, or puts its text into the page when that page is open already.
        func show(_ new: PageContent, in webView: WKWebView) {
            let old = content
            guard old?.body != new.body else { return }
            content = new
            guard loading == nil, let old, new.isSamePage(as: old) else { return load(new, in: webView) }
            Task {
                // Another text or page may have been asked for since.
                guard content == new, loading == nil else { return }
                do {
                    try await PagePlace.replaceBody(of: webView, with: new.body)
                } catch {
                    // Only while it is still the page to show: another may have been asked for meanwhile.
                    if content == new, loading == nil { load(new, in: webView) }
                }
            }
        }

        private func load(_ content: PageContent, in webView: WKWebView) {
            loading = webView.loadHTMLString(PageTemplate.document(body: content.body, anchor: content.anchor),
                                             baseURL: URL(string: "fieldguide:///"))
        }

        func webView(_: WKWebView, didFinish navigation: WKNavigation!) {
            if navigation === loading { loading = nil }
        }

        func webView(_: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url, navigationAction.navigationType == .linkActivated,
                  !PageTemplate.isAnchor(url) else {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            onLink(url)
        }
    }
}

#if os(iOS)
extension EntryWebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView { makeWebView(context: context) }
    func updateUIView(_ webView: WKWebView, context: Context) { update(webView, context: context) }
}
#else
extension EntryWebView: NSViewRepresentable {
    func makeNSView(context: Context) -> WKWebView { makeWebView(context: context) }
    func updateNSView(_ webView: WKWebView, context: Context) { update(webView, context: context) }
}
#endif

/// What a web view shows: a page's text, and the heading it opens at.
struct PageContent: Equatable {
    let id: String?
    let body: String
    var anchor = ""

    /// Whether this is new text for the page `other` shows, rather than another page.
    func isSamePage(as other: PageContent) -> Bool {
        id != nil && id == other.id && anchor == other.anchor
    }
}

/// Wraps a page body in a document that loads the stylesheet.
enum PageTemplate {
    /// Whether a link goes to a heading of the page itself (`#id`), which the web view scrolls to.
    static func isAnchor(_ url: URL) -> Bool {
        url.scheme == "fieldguide" && url.fragment != nil && (url.path.isEmpty || url.path == "/")
    }

    /// `body` as a page that shows its text before its art (`LatePictures`), and scrolls to the element with the id
    /// `anchor` once loaded; "" stays at the top.
    static func document(body: String, anchor: String = "") -> String {
        """
        <!doctype html><html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <link rel="stylesheet" href="fieldguide:///style/entry.css">\(scrolling(to: anchor))</head>
        <body>\(LatePictures.afterText(in: body))</body></html>
        """
    }

    /// A script that scrolls to `anchor` once the page is laid out; art that comes later doesn't move it away. The id
    /// goes in percent-encoded, so no id can break out of the script's string.
    static func scrolling(to anchor: String) -> String {
        guard !anchor.isEmpty,
              let encoded = anchor.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else { return "" }
        return "<script>addEventListener(\"load\", () => document.getElementById(decodeURIComponent(\"\(encoded)\"))"
            + "?.scrollIntoView())</script>"
    }
}

/// Serves `fieldguide:///images/…`, `fieldguide:///fonts/…` and `fieldguide:///style/entry.css`; a creature's art
/// from the user's PDFs for `fieldguide:///images/creature/<key>`, and an item's for
/// `fieldguide:///images/item/…` (`ItemArtPath`), else its icon.
@MainActor
final class ResourceSchemeHandler: NSObject, WKURLSchemeHandler {
    /// Creature and item art on a page is drawn this large on its long side.
    static let artPixels = 1024
    nonisolated static let creaturePrefix = "/images/creature/"
    nonisolated static let itemPrefix = "/images/item/"
    nonisolated static let imagesPrefix = "/images/"

    let data: DataLocation
    let pdfArt: ArtModel
    /// Requests the web view has stopped waiting for, which must not be answered.
    private var stopped: Set<ObjectIdentifier> = []

    init(data: DataLocation, pdfArt: ArtModel) {
        self.data = data
        self.pdfArt = pdfArt
    }

    func webView(_: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let path = url.path.removingPercentEncoding ?? url.path
        if path.hasPrefix(Self.creaturePrefix) {
            let key = String(path.dropFirst(Self.creaturePrefix.count))
            Task {
                let body = await creaturePNG(key)
                answer(task, url: url, body: body, mimeType: "image/png")
            }
            return
        }
        if let item = ItemArtPath(path: String(path.dropFirst(Self.imagesPrefix.count))) {
            Task { await answerItem(item, task: task, url: url) }
            return
        }
        let file = file(for: url)
        answer(task, url: url, body: file.flatMap { try? Data(contentsOf: $0) },
               mimeType: file.map(Self.mimeType(of:)) ?? "")
    }

    /// The creature's art from the user's PDFs; a custom creature's is the store screenshots' art when it is set.
    private func creaturePNG(_ key: String) async -> Data? {
        if CreatureLibraryContents.isCustomKey(key), let art = StoreScreenshotArt.picture {
            return ArtModel.png(of: art)
        }
        return await pdfArt.png(forCreature: key, maxPixels: Self.artPixels)
    }

    /// The item's art from the user's decks, else its stored icon.
    private func answerItem(_ item: ItemArtPath, task: any WKURLSchemeTask, url: URL) async {
        if let body = await pdfArt.png(forItem: item, maxPixels: Self.artPixels) {
            answer(task, url: url, body: body, mimeType: "image/png")
            return
        }
        let icon = item.fallback.isEmpty || item.fallback.contains("..") ? nil
            : data.images.appendingPathComponent(item.fallback, isDirectory: false)
        answer(task, url: url, body: icon.flatMap { try? Data(contentsOf: $0) },
               mimeType: icon.map(Self.mimeType(of:)) ?? "")
    }

    func webView(_: WKWebView, stop task: any WKURLSchemeTask) {
        stopped.insert(ObjectIdentifier(task))
    }

    private func answer(_ task: any WKURLSchemeTask, url: URL, body: Data?, mimeType: String) {
        guard stopped.remove(ObjectIdentifier(task)) == nil else { return }
        guard let body else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        task.didReceive(URLResponse(url: url, mimeType: mimeType, expectedContentLength: body.count,
                                    textEncodingName: nil))
        task.didReceive(body)
        task.didFinish()
    }

    func file(for url: URL) -> URL? {
        let path = url.path.removingPercentEncoding ?? url.path
        if path == "/style/entry.css" { return EntryWebView.stylesheet }
        for (prefix, folder) in [("/images/", data.images), ("/fonts/", data.fonts)] where path.hasPrefix(prefix) {
            let relative = String(path.dropFirst(prefix.count))
            guard !relative.contains("..") else { return nil }
            return folder.appendingPathComponent(relative, isDirectory: false)
        }
        return nil
    }

    static func mimeType(of file: URL) -> String {
        switch file.pathExtension.lowercased() {
        case "css": "text/css"
        case "webp": "image/webp"
        case "png": "image/png"
        case "jpg", "jpeg": "image/jpeg"
        case "svg": "image/svg+xml"
        case "woff2": "font/woff2"
        case "ttf": "font/ttf"
        default: "application/octet-stream"
        }
    }
}

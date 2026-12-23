import WebKit

/// Puts new text into a page that is already open, and keeps the reader's place: loading the page again would start it
/// at the top.
enum PagePlace {
    /// Replaces the body with `body`. The place is the first block on screen that the new text has too, which goes
    /// back to the height it was at; with none left, the page stays scrolled as far as it was. A page at its top
    /// stays there.
    /// Pictures can change the layout as they load, so the block is put back once more after them, unless the reader
    /// scrolled meanwhile or a newer text replaced it. Blocks with the same text are told apart by their order, so one
    /// more of them above can hand the place to its neighbor; rare enough to accept.
    private static let script = """
        const texts = () => {
          const seen = new Map();
          return [...document.body.querySelectorAll("h1, h2, h3, h4, h5, h6, p, li, tr, dt, dd")].map(element => {
            const text = element.tagName + " " + element.textContent.trim();
            const count = (seen.get(text) ?? 0) + 1;
            seen.set(text, count);
            return {id: count + " " + text, element};
          });
        };
        const isScrolled = scrollY > 0;
        const old = texts().map(({id, element}) => ({id, rect: element.getBoundingClientRect()}));
        const first = old.findIndex(({rect}) => rect.height > 0 && rect.bottom > 0);
        const places = first < 0 ? [] : [...old.slice(first), ...old.slice(0, first).reverse()];
        const before = scrollY;
        document.body.innerHTML = body;
        if (!isScrolled) return;
        const elements = new Map(texts().map(({id, element}) => [id, element]));
        const place = places.find(({id}) => elements.has(id));
        const putBack = () => {
          const top = place ? scrollY + elements.get(place.id).getBoundingClientRect().top - place.rect.top : before;
          scrollTo({top, behavior: "instant"});
          return scrollY;
        };
        const after = putBack();
        await Promise.all([...document.images].map(image => image.decode().catch(() => {})));
        if (scrollY === after && (!place || elements.get(place.id).isConnected)) putBack();
        """

    /// Throws when the page can't run the script, as after its process ended.
    @MainActor
    static func replaceBody(of webView: WKWebView, with body: String) async throws {
        _ = try await webView.callAsyncJavaScript(script, arguments: ["body": body], contentWorld: .page)
    }
}

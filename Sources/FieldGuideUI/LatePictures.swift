/// Lets a page show its text before the pictures that can take long: a creature's or item's art, which waits its turn
/// while a PDF is read or a picture comes from iCloud. On iOS, WebKit draws nothing of a new page until its pictures
/// are there, except for lazy ones (#282).
enum LatePictures {
    private static let sources = [ResourceSchemeHandler.creaturePrefix, ResourceSchemeHandler.itemPrefix]
        .map { "src=\"fieldguide://\($0)" }

    /// `body` for a new page, its late pictures (known by their address) lazy, with the script that keeps the
    /// reader's place when they come.
    static func afterText(in body: String) -> String {
        let lazy = sources.reduce(body) { $0.replacingOccurrences(of: $1, with: "loading=\"lazy\" \($1)") }
        return lazy == body ? body : script + lazy
    }

    /// Newer versions of WebKit keep the place by themselves (`overflow-anchor`). For the others, this scrolls on by as
    /// much as a late picture makes its header taller, unless the page is at its top. The height without the picture
    /// is measured then, since turning the iPad changes it too. The picture's box can't be kept free from the start:
    /// its shape isn't known before its file is read, behind the same wait.
    private static let script = """
        <script>CSS.supports("overflow-anchor", "auto") || document.addEventListener("load", ({target}) => {
          const header = target.closest?.(".entry-header");
          if (target.loading !== "lazy" || !header || scrollY === 0) return;
          const height = header.offsetHeight;
          target.style.display = "none";
          const before = header.offsetHeight;
          target.style.display = "";
          scrollBy({top: height - before, behavior: "instant"});
        }, true);</script>
        """
}

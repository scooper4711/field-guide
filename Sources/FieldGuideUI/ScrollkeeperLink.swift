import Foundation
import Observation
import TablesideShared

/// Scrollkeeper as Field Guide sees it, following its app-handoff contract: Field Guide asks for the list of titles
/// the user owns, which Scrollkeeper hands over as a file, and asks it to open a title, whose PDFs Scrollkeeper
/// downloads when needed and opens in Field Guide. Only Scrollkeeper for the Mac answers these requests. On the iPad
/// Field Guide reads the library list Scrollkeeper keeps in the Tableside Toolkit's App Group instead, and a request
/// brings Scrollkeeper forward to download the title: nothing comes back, so Field Guide looks in the list again when
/// the user returns (`takeArrivals()`).
///
/// The kit's `ScrollkeeperBridge` is for an app that opens one title at a time. Field Guide follows many books and
/// whether each has been read, so it keeps a link of its own over the kit's launchers.
@MainActor
@Observable
public final class ScrollkeeperLink {
    public static let bundleIdentifier = "io.github.scooper4711.Scrollkeeper"
    /// The extension of the list Scrollkeeper hands over.
    public static let indexExtension = "scrollkeeperindex"

    /// Whether each title the user owns, by SKU, has an up-to-date copy on disk; empty until the list arrives.
    public private(set) var owned: [String: Bool] = [:]
    /// The SKU of the title Field Guide asked Scrollkeeper for, and how that is going.
    public private(set) var requested: (sku: String, status: String)?
    /// True when Scrollkeeper is there to download a title (`download(sku:)`), as of the last look at its library.
    public private(set) var downloadsOnRequest = false
    /// The titles Scrollkeeper was sent to download without telling Field Guide when it's done, by SKU.
    @ObservationIgnored private var awaited: Set<String> = []
    @ObservationIgnored private let launcher: ApplicationLauncher?

    public init(launcher: ApplicationLauncher?) {
        self.launcher = launcher
        downloadsOnRequest = isInstalled
    }

    /// The link over the system's apps: on the Mac, `NSWorkspace`; on the iPad, `UIApplication`. Scrollkeeper's
    /// folder can outlive the app there, and versions before 2.0.1 take no links, so the launcher isn't given the
    /// folder: Scrollkeeper then counts as installed only when its link opens.
    public static func standard() -> ScrollkeeperLink {
        #if os(macOS)
        ScrollkeeperLink(launcher: WorkspaceLauncher())
        #else
        ScrollkeeperLink(launcher: PadLauncher(scrollkeeperFolder: nil))
        #endif
    }

    public var isInstalled: Bool { launcher?.isInstalled(Self.bundleIdentifier) ?? false }

    /// True when Scrollkeeper works in the background and hands over what it's asked for: on the Mac.
    public var answersRequests: Bool { launcher?.takesRequests ?? false }

    /// Takes what the user owns from Scrollkeeper's library list in its App Group folder, without asking
    /// Scrollkeeper: every title it lists is owned, and downloaded when an up-to-date copy is on disk. Leaves
    /// `owned` as it is when there is no list Field Guide can read.
    public func readSharedLibrary(in folder: URL? = ToolkitGroup.scrollkeeperFolder()) {
        downloadsOnRequest = isInstalled
        guard let folder, case let .loaded(library) = ScrollkeeperLibrary.read(from: folder) else { return }
        owned = Dictionary(library.titles.map { ($0.sku, $0.downloaded) }) { first, _ in first }
    }

    /// True when the user owns the title, so Scrollkeeper can download it.
    public func owns(sku: String?) -> Bool {
        sku.map { owned[$0] != nil } ?? false
    }

    /// True when Scrollkeeper's list says the user doesn't own the title; false when that can't be known: no SKU,
    /// or no list yet.
    public func lacks(sku: String?) -> Bool {
        guard let sku, !owned.isEmpty else { return false }
        return owned[sku] == nil
    }

    /// Asks Scrollkeeper, staying in the background, to hand over the list of titles.
    public func requestIndex() {
        guard answersRequests, isInstalled else { return }
        launcher?.openInBackground(Self.requestURL(host: "index", sku: nil))
    }

    /// Asks Scrollkeeper to download the title when needed and open its PDFs in Field Guide, or where it doesn't
    /// answer, brings it forward to download the title there.
    public func download(sku: String) {
        guard answersRequests else {
            awaited.insert(sku)
            launcher?.openInForeground(Self.requestURL(host: "download", sku: sku))
            return
        }
        requested = (sku, "Asking Scrollkeeper…")
        launcher?.openInBackground(Self.requestURL(host: "open", sku: sku))
    }

    /// Looks in Scrollkeeper's library for the titles it was brought forward for, and says whether any is there now;
    /// each is told once. One it is still downloading stays awaited.
    public func takeArrivals(in folder: URL? = ToolkitGroup.scrollkeeperFolder()) -> Bool {
        guard !awaited.isEmpty else { return false }
        readSharedLibrary(in: folder)
        let arrived = awaited.filter { owned[$0] == true }
        awaited.subtract(arrived)
        return !arrived.isEmpty
    }

    /// Reads the list Scrollkeeper handed over: `{ "formatVersion": 1, "titles": [{ "sku", "downloaded" }] }`.
    public func receiveIndex(_ file: URL) {
        guard let data = try? Data(contentsOf: file),
              let index = try? JSONDecoder().decode(ScrollkeeperIndex.self, from: data),
              index.formatVersion == 1 else { return }
        owned = Dictionary(index.titles.map { ($0.sku, $0.downloaded) }) { first, _ in first }
    }

    /// Takes a status link: `fieldguide://handoff?sku=…&state=downloading|done|failed[&fraction=…][&reason=…]`.
    public func receiveStatus(_ url: URL) {
        guard url.scheme == "fieldguide", url.host == "handoff" else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) in items.first { $0.name == name }?.value ?? "" }
        guard let sku = requested?.sku, value("sku") == sku else { return }
        switch value("state") {
        case "downloading":
            let percent = Int((Double(value("fraction")) ?? 0) * 100)
            requested = (sku, "Scrollkeeper is downloading… \(percent)%")
        case "done": requested = nil
        case "failed": requested = (sku, "Scrollkeeper couldn't open it: \(value("reason"))")
        default: break
        }
    }

    static func requestURL(host: String, sku: String?) -> URL {
        var components = URLComponents()
        components.scheme = "scrollkeeper"
        components.host = host
        components.queryItems = (sku.map { [URLQueryItem(name: "sku", value: $0)] } ?? [])
            + [URLQueryItem(name: "app", value: "fieldguide")]
        // The components are all set above, so they make a URL.
        return components.url! // swiftlint:disable:this force_unwrapping
    }
}

/// The part of Scrollkeeper's title index Field Guide reads (its app-handoff design defines the rest).
private struct ScrollkeeperIndex: Decodable {
    struct Title: Decodable {
        let sku: String
        let downloaded: Bool
    }

    let formatVersion: Int
    let titles: [Title]
}

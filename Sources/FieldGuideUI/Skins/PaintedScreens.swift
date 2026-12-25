import ArtPieces
import FieldGuideKit
import FieldGuideSkins
import PaintedSkins
import SwiftUI

/// How the long lists' rows look: Parchment's paper banners, which Starship draws as its plates.
enum EntryRowStyle {
    /// Clears the hexagon's points and the banner's slope.
    static let inset: CGFloat = 12
    static let look = SkinRowLook.banner
}

extension View {
    /// The skin's background behind a scrolling list or page, with the bars' text in its ink.
    func skinScreen() -> some View { modifier(SkinScreen()) }

    /// The skin's background behind a screen that only says it is empty, filling the space it is given: on the Mac
    /// such a view is no larger than its text.
    func emptySkinScreen() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity).skinScreen()
    }

    /// A list row on the skin's banner, as `state` has it; today's row in Flat.
    func entryRow(_ state: SkinRowState) -> some View { modifier(EntryRowFace(state: state)) }

    /// An entry's page on the skin's panel, under its name and level; the page alone in Flat.
    func paintedPage(_ page: EntryPage, level: Int?) -> some View { modifier(PaintedPage(page: page, level: level)) }
}

private struct SkinScreen: ViewModifier {
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if let face = skin.face(.background) {
            content.scrollContentBackground(.hidden)
                .background { SkinBackground { Color.clear }.ignoresSafeArea() }
                .environment(\.colorScheme, face.colorScheme)
                #if os(iOS)
                .toolbarColorScheme(face.colorScheme, for: .navigationBar)
                #endif
        } else {
            content
        }
    }
}

private struct EntryRowFace: ViewModifier {
    let state: SkinRowState
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        let isFlat = skin.id == .flat
        content
            .padding(.horizontal, isFlat ? 0 : EntryRowStyle.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .skinListRow(state, look: EntryRowStyle.look) { $0 }
            .listRowSeparator(isFlat ? .automatic : .hidden)
    }
}

private struct PaintedPage: ViewModifier {
    let page: EntryPage
    let level: Int?
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content
        } else {
            VStack(alignment: .leading, spacing: 8) {
                EntryHeading(name: page.name, level: level)
                content
            }
            .padding(.horizontal, 26).padding(.top, 22).padding(.bottom, 16)
            .skinPanel { $0 }
            .padding(6)
            .skinScreen()
        }
    }
}

/// The entry's name on its plate and its level on a pennant or hexagon, over the page, which hides its own heading.
struct EntryHeading: View {
    let name: String
    let level: Int?
    @Environment(\.skin) private var skin

    var body: some View {
        HStack(spacing: 10) {
            Text(name).font(.title2.width(.condensed).bold()).textCase(.uppercase)
                .padding(.vertical, 6).padding(.horizontal, skin.face(.heading) == nil ? 0 : 16)
                .skinFace(.heading) { $0 }
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            if let level {
                SkinLevel(level) { Text("Level \(level)") }
            }
        }
    }
}

extension Skin {
    /// The stylesheet that gives a page the panel's ink and hides its heading's name, which `EntryHeading` shows, from
    /// sight and VoiceOver; the heading's action glyph stays, at `entry.css`'s size. Nil in Flat.
    var pageStyle: String? {
        style(of: .panel).map { $0 + Self.hiddenName + "body{padding:4px 0 24px}" }
    }

    private static let hiddenName =
        ".entry-header h1{font-size:0;letter-spacing:0;visibility:hidden}"
        + ".entry-header h1 .action-glyph{font-size:calc(25px * var(--text-scale));visibility:visible}"

    /// The same for a popover's page, which keeps its own heading.
    var peekStyle: String? { style(of: .popover) }

    private func style(of slot: SkinSlot) -> String? {
        guard let face = face(slot) else { return nil }
        return PageColors(face).stylesheet
    }
}

/// A face's ink as the page's colors, set after `entry.css` so they win in dark mode too.
struct PageColors: Equatable {
    var text: HexColor
    var muted: HexColor
    var link: HexColor
    var isDark: Bool

    init(_ face: SkinFace) {
        self.init(text: face.ink.primary, muted: face.ink.secondary, link: face.ink.accent,
                  isDark: face.colorScheme == .dark)
    }

    init(text: HexColor, muted: HexColor, link: HexColor, isDark: Bool) {
        self.text = text
        self.muted = muted
        self.link = link
        self.isDark = isDark
    }

    var stylesheet: String {
        let edges = isDark ? "" : Self.lightDiagramEdges.sorted { $0.key < $1.key }
            .map { "--\($0.key):\(Self.css($0.value))!important;" }.joined()
        return """
        :root{--text:\(Self.css(text))!important;--muted:\(Self.css(muted))!important;\
        --link:\(Self.css(link))!important;--rule:\(Self.css(muted))!important;--panel:transparent!important;\
        \(edges)color-scheme:\(isDark ? "dark" : "light")!important}
        """
    }

    /// Darker tones of `entry.css`'s diagram lines and bars for a light painted panel, which is darker than Flat's
    /// white: each keeps its hue and reaches 3:1 on Parchment's panel. The areas' light fills stay, since the
    /// outline in a stronger tone bounds each area.
    static let lightDiagramEdges: [String: HexColor] = [
        "outline-2": 0x805800, "outline-4": 0x676200, "outline-5": 0x1C658F, "area-origin": 0xB52838,
        "detection-hide": 0x00649D, "detection-found": 0x9C4600,
        "degree-critical-success": 0x006D4E, "degree-success": 0x00649D, "degree-failure": 0x815700,
        "degree-critical-failure": 0x9F4400
    ]

    private static func css(_ color: HexColor) -> String { String(format: "#%06X", color.value) }
}

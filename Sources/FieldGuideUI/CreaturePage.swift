import BattleCards
import Bestiary
import PaintedSkins
import SwiftUI

/// How a creature's page is shown: its stat block, or its lore. `card` keeps the raw value of the battle card, which
/// the stat block replaced, so a stored choice holds.
enum CreatureView: String, CaseIterable, Identifiable {
    case card
    case lore

    var id: Self { self }

    var title: String {
        switch self {
        case .card: "Stats"
        case .lore: "Lore"
        }
    }

    /// The bestiary key of the creature on an entry page (`Compendium.<system>.<pack>.Actor.<id>` becomes
    /// `<system>.<pack>.<id>`), or a custom creature's own (`custom.<id>`); nil for other pages.
    static func creatureKey(ofEntry id: String) -> String? {
        if CreatureLibraryContents.isCustomKey(id) { return id }
        let parts = id.split(separator: ".")
        guard parts.count == 5, parts[0] == "Compendium", parts[3] == "Actor" else { return nil }
        return "\(parts[1]).\(parts[2]).\(parts[4])"
    }
}

/// A creature's or complex hazard's page, written like an item's, with a button over its lower right corner that
/// opens its battle card full screen, and below it the note on art whose PDF is missing, when there is one. The
/// button shows for a few seconds when the page opens, so people learn of it (#271), and then, as Photos' controls
/// do, after a tap on the page (another tap hides it) or while the pointer is over that corner; always with
/// VoiceOver, Switch Control or the Mac's keyboard navigation. Hidden, it leaves an accessibility element in its
/// place for Voice Control (which apps can't detect), and View > Show Battle Card (Shift-Command-B) opens the card
/// from the keyboard.
struct CreaturePageBar: ViewModifier {
    let creature: Creature
    let key: String
    @Environment(ArtModel.self) private var pdfArt
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppSkins.style) private var style
    /// Room after a creature page's last line, so it scrolls clear of the floating button.
    static let pageEnd = "<div class=\"button-room\"></div>"

    /// The page's own: a flag kept elsewhere would reopen the card when the page comes back.
    @State private var showsCard = false
    @State private var hint = CardButtonHint.waiting
    @State private var tapShowsButton = false
    @State private var pointerInCorner = false
    @State private var pointerOnButton = false
    /// The pages under the top of the stack stay alive, and would otherwise answer Show Battle Card too.
    @Environment(\.isPageOnTop) private var isOnTop
    @Environment(\.battleCardRequests) private var cardRequests

    private var showsButton: Bool {
        hint == .showing || tapShowsButton || pointerInCorner || pointerOnButton || voiceOver || switchControl
            || Self.keyboardNavigation
    }

    /// The Mac's "Keyboard navigation" setting, which moves focus to every control; iOS doesn't report Full Keyboard
    /// Access, whose users have the menu command's shortcut.
    private static var keyboardNavigation: Bool {
        #if os(macOS)
        NSApplication.shared.isFullKeyboardAccessEnabled
        #else
        false
        #endif
    }

    private var pagePointer: PagePointer {
        PagePointer(tapped: { tapShowsButton.toggle() }, hoversCorner: { pointerInCorner = $0 },
                    opened: { hint.pageOpened() })
    }

    func body(content: Content) -> some View {
        content
            .environment(\.pagePointer, pagePointer)
            .task(id: hint) { await $hint.end(after: .seconds(3)) }
            // Over the page, which leaves room after its last line (`CreaturePageBar.pageEnd`) so the end scrolls
            // clear of the button (Stephen's choice over a bar below the page, which took a line from every page).
            // Made anew each time it shows: a button kept at zero opacity kept an accessibility frame from before the
            // status bar below the page came or went, which a UI test then tapped beside it.
            .overlay(alignment: .bottomTrailing) {
                if showsButton { cardButton.transition(.opacity) } else { voiceControlTarget }
            }
            .onChange(of: cardRequests?.isPending) {
                guard isOnTop, let cardRequests, cardRequests.isPending else { return }
                cardRequests.isPending = false
                showsCard = true
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: showsButton)
            // Below the page, inside its painted screen, so the note takes the screen's colors; only when art is
            // missing.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                let missing = pdfArt.missingSources(forCreature: key)
                if !missing.isEmpty {
                    MissingArtNote(sources: missing)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                }
            }
            // The card is drawn where it opens, which on the Mac is the window's host, outside this page: it takes
            // its art and glossary with it. Without art it has no back to flip to (#47).
            .battleCardFullScreen(isPresented: $showsCard, hasBack: pdfArt.hasCardArt(forCreature: key)) {
                BattleCard(creature: creature).cardEnvironment(pdfArt, style: style)
            } back: {
                CardBack(name: creature.name, game: creature.game, traits: creature.traits.traits) {
                    ArtPicture(path: key)
                }
                .cardEnvironment(pdfArt, style: style)
            }
    }

    /// Where the button shows, for Voice Control's "Tap Battle Card": an element that opens the card, which a touch
    /// passes through to the page (showing the button).
    private var voiceControlTarget: some View {
        Color.clear
            .frame(width: 44, height: 44)
            .padding()
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel("Battle Card")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("battle-card-hidden")
            .accessibilityAction { showsCard = true }
    }

    private var cardButton: some View {
        Button("Battle Card", systemImage: "arrow.up.left.and.arrow.down.right") {
            // The card covers the button, which then may not see the pointer leave.
            pointerOnButton = false
            showsCard = true
        }
            .labelStyle(.iconOnly)
            .font(.title2)
            .buttonStyle(.borderless)
            .padding(10)
            .background(.ultraThinMaterial, in: Circle())
            .help("Show the battle card full screen")
            .accessibilityIdentifier("battle-card")
            // Over the button, the page may not see the pointer: the button keeps itself shown.
            .onHover { pointerOnButton = $0 }
            .padding()
    }
}

/// Shows the battle card button for a few seconds once the page's text is there, once a page: not again when its text
/// changes, as between Stats and Lore.
enum CardButtonHint {
    case waiting, showing, over

    mutating func pageOpened() {
        if self == .waiting { self = .showing }
    }
}

extension Binding<CardButtonHint> {
    /// Ends the hint that shows after `time`, unless the page is covered or closed before; it shows again then.
    @MainActor
    func end(after time: Duration) async {
        guard wrappedValue == .showing, (try? await Task.sleep(for: time)) != nil else { return }
        wrappedValue = .over
    }
}

extension View {
    /// The page of `creature`, with its battle card button (`CreaturePageBar`).
    func creaturePage(_ creature: Creature, key: String) -> some View {
        modifier(CreaturePageBar(creature: creature, key: key))
    }
}

/// View > Show Battle Card's request, which the creature page on screen takes: a page updated late, after it was
/// covered, finds none left to answer.
@MainActor @Observable
final class BattleCardRequests {
    var isPending = false
}

extension EnvironmentValues {
    /// The requests that the creature page on screen answers; set by `EntryDetailView`, above its stack.
    @Entry var battleCardRequests: BattleCardRequests?
}

/// Card backs draw the art this large on its long side; the art store scales to the size asked for.
private let cardArtPixels = 1600

extension ArtModel {
    /// Whether a card's back has art to show: the creature's, or the store screenshots'.
    func hasCardArt(forCreature key: String) -> Bool {
        StoreScreenshotArt.picture != nil || hasArt(forCreature: key)
    }
}

extension View {
    /// What a battle card draws with: the style's art, the glossary for its linked words, and the creature art from
    /// the user's PDFs (or the store screenshots' art).
    func cardEnvironment(_ pdfArt: ArtModel, style: SkinStyle) -> some View {
        environment(\.cardArt, AppSkins.cardArt(style, pieces: pdfArt.cardArt))
            .environment(\.glossary, GlossaryContext(bestiary: pdfArt.bestiary))
            .environment(\.artPictureLoader, ArtPictureLoader { [pdfArt] key in
                if let art = StoreScreenshotArt.picture { return art }
                return await pdfArt.picture(forCreature: key, maxPixels: cardArtPixels)
            })
    }
}

/// Which PDFs a creature's art came from that have since been deleted.
struct MissingArtNote: View {
    let sources: [String]

    var body: some View {
        if !sources.isEmpty {
            Label("Art needs \(sources.formatted()), which was deleted or moved.",
                  systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .skinInk(.secondary) { $0.foregroundStyle(.secondary) }
        }
    }
}

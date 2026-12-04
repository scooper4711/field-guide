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

/// A creature's or complex hazard's page, written like an item's, with a bar below it: the note on art whose PDF is
/// missing, and a button that opens its battle card full screen.
struct CreaturePageBar: ViewModifier {
    let creature: Creature
    let key: String
    @Environment(ArtModel.self) private var pdfArt
    @AppStorage(AppStyle.key) private var style = AppStyle.standard
    /// The page's own: a flag kept elsewhere would reopen the card when the page comes back.
    @State private var showsCard = false

    func body(content: Content) -> some View {
        content
            // Below the page rather than over it, so its last line scrolls clear of the button; inside its painted
            // screen, so the note takes the screen's colors.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack(spacing: 12) {
                    MissingArtNote(sources: pdfArt.missingSources(forCreature: key))
                    Spacer(minLength: 0)
                    Button("Battle Card", systemImage: "arrow.up.left.and.arrow.down.right") { showsCard = true }
                        .labelStyle(.iconOnly)
                        .font(.title2)
                        .buttonStyle(.borderless)
                        .padding(10)
                        .background(.ultraThinMaterial, in: Circle())
                        .help("Show the battle card full screen")
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            // The card is drawn where it opens, which on the Mac is the window's host, outside this page: it takes
            // its art and glossary with it.
            .battleCardFullScreen(isPresented: $showsCard) {
                BattleCard(creature: creature).cardEnvironment(pdfArt, style: style)
            } back: {
                CardBack(name: creature.name, game: creature.game, traits: creature.traits.traits) {
                    ArtPicture(path: key)
                }
                .cardEnvironment(pdfArt, style: style)
            }
    }
}

extension View {
    /// The page of `creature`, with its bar below it (`CreaturePageBar`).
    func creaturePage(_ creature: Creature, key: String) -> some View {
        modifier(CreaturePageBar(creature: creature, key: key))
    }
}

/// Card backs draw the art this large on its long side; the art store scales to the size asked for.
private let cardArtPixels = 1600

extension View {
    /// What a battle card draws with: the style's art, the glossary for its linked words, and the creature art from
    /// the user's PDFs (or the store screenshots' art).
    func cardEnvironment(_ pdfArt: ArtModel, style: SkinStyle) -> some View {
        environment(\.cardArt, AppStyle.cardArt(style, pieces: pdfArt.cardArt))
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

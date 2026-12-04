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

/// A creature's battle card (Tabletop Kit's interactive card): a tap on empty card area shows the icons that turn
/// it over to the art from the user's PDFs and show it full screen; linked words open glossary popovers.
struct CreatureCardView: View {
    /// Card backs draw the art this large on its long side; the art store scales to the size asked for.
    static let artPixels = 1600
    let creature: Creature
    let key: String
    @Environment(ArtModel.self) private var pdfArt
    @AppStorage(AppStyle.key) private var style = AppStyle.standard

    var body: some View {
        VStack(spacing: 12) {
            FittedCard {
                InteractiveBattleCard {
                    BattleCard(creature: creature)
                } back: {
                    CardBack(name: creature.name, game: creature.game, traits: creature.traits.traits) {
                        ArtPicture(path: key)
                    }
                }
                // A new choice of art in another app draws the card again with it (R6.6).
                .id("\(key)#\(pdfArt.artChoiceTag(forCreature: key))")
            }
            MissingArtNote(sources: pdfArt.missingSources(forCreature: key))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cardEnvironment(pdfArt, style: style)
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

extension View {
    /// What a battle card draws with: the style's art, the glossary for its linked words, and the creature art from
    /// the user's PDFs (or the store screenshots' art).
    func cardEnvironment(_ pdfArt: ArtModel, style: SkinStyle) -> some View {
        environment(\.cardArt, AppStyle.cardArt(style, pieces: pdfArt.cardArt))
            .environment(\.glossary, GlossaryContext(bestiary: pdfArt.bestiary))
            .environment(\.artPictureLoader, ArtPictureLoader { [pdfArt] key in
                if let art = StoreScreenshotArt.picture { return art }
                return await pdfArt.picture(forCreature: key, maxPixels: CreatureCardView.artPixels)
            })
    }
}

/// A card laid out at its own width and scaled up as a whole to fill a wider space, so its text wraps the same in
/// any column, whether the sidebar shows or not. A narrower space (a phone) lays the card out at the space's own
/// width instead: shrinking it would make its text smaller than the rest of the app's.
struct FittedCard<Card: View>: View {
    static var fullWidth: CGFloat { 440 }
    @ViewBuilder let card: Card

    var body: some View {
        GeometryReader { proxy in
            let scale = Self.scale(toFit: proxy.size.width)
            card
                .frame(width: Self.layoutWidth(toFit: proxy.size.width), height: proxy.size.height / scale)
                .scaleEffect(scale, anchor: .top)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
    }

    /// The width the card is laid out at: its full width, or `width` when that is narrower; the full width before
    /// there is a width.
    static func layoutWidth(toFit width: CGFloat) -> CGFloat {
        width > 0 ? min(width, fullWidth) : fullWidth
    }

    /// How much the card is scaled to fill `width`: never below 1, so its text is never shrunk; not at all before
    /// there is a width.
    static func scale(toFit width: CGFloat) -> CGFloat {
        width > 0 ? width / layoutWidth(toFit: width) : 1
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

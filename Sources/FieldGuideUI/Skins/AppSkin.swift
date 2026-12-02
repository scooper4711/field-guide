import ArtPieces
import BattleCards
import FieldGuideKit
import PaintedSkins
import SwiftUI

/// The style preference, kept per device. Unset means Painted, which shows Flat until the skins' art is imported.
enum AppStyle {
    static let key = "style"
    static let standard = SkinStyle.painted

    /// The battle cards' UI art in a style. Chosen Flat, the cards use no Rexard art either; without the skins' art
    /// they keep theirs.
    static func cardArt(_ style: SkinStyle, pieces: CardArtPieces) -> CardArtPieces {
        style == .flat ? CardArtPieces(folder: nil) : pieces
    }
}

extension SkinSlot {
    /// An entry's name over its page.
    static let heading = SkinSlot(rawValue: "fieldGuideHeading")
}

/// Field Guide's skins: the kit's tables with its levels, and a name plate in Starship.
enum AppSkins {
    static let catalog = SkinCatalog(tables: [.parchment.adding(.levels), .starship.adding(.levels).adding(starship)])

    private static let starship: [SkinSlot: SkinFace] = [
        .heading: SkinFace([SkinLayer(.piece("starship-row-selected"), caps: .all(0.3))], ground: 0x3C9DAC,
                           ink: .only(0x041A24))
    ]

    /// The skins' art in a data folder, read once.
    @MainActor static func art(in data: DataLocation) -> SkinArt {
        let folder = data.skinArt
        if let art = loaded[folder] { return art }
        let art = SkinArt(folder: folder)
        loaded[folder] = art
        return art
    }

    @MainActor private static var loaded: [URL: SkinArt] = [:]

    /// Whether Style is offered: when a painted skin's art is all there.
    @MainActor static func offersStyle(in data: DataLocation) -> Bool {
        !catalog.completeSkins(in: art(in: data)).isEmpty
    }

    /// The game whose skin a system wears.
    static func game(of system: GameSystem) -> SkinGame {
        system == .starfinder ? .starfinder : .pathfinder
    }
}

extension DataLocation {
    /// The painted skins' art.
    public var skinArt: URL { folder.appendingPathComponent("SkinArt") }
}

extension View {
    /// The skin of the system shown, by this device's style, for everything inside, the sheets presented there
    /// included.
    func appSkin() -> some View { modifier(AppSkinModifier()) }
}

private struct AppSkinModifier: ViewModifier {
    @Environment(CatalogStore.self) private var store
    @AppStorage(AppStyle.key) private var style = AppStyle.standard

    func body(content: Content) -> some View {
        content.environment(\.skin, AppSkins.catalog.skin(style, for: AppSkins.game(of: store.system),
                                                          art: AppSkins.art(in: store.data)))
    }
}

/// Painted or Flat, offered only when a painted skin's art is all there.
struct StylePicker: View {
    let data: DataLocation
    @AppStorage(AppStyle.key) private var style = AppStyle.standard

    var body: some View {
        if AppSkins.offersStyle(in: data) {
            Picker("Style", selection: $style) {
                ForEach(SkinStyle.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
        }
    }
}

import ArtPieces
import BattleCards
import FieldGuideKit
import FieldGuideSkins
import PaintedSkins
import SwiftUI

/// Field Guide's skins (`FieldGuideSkinTables`), their art, and the Style setting.
enum AppSkins {
    static let catalog = FieldGuideSkinTables.catalog
    /// The style, kept per device for the whole app. Unset means Painted, which shows Flat until the skins' art is
    /// imported.
    static let style = SkinStyleSetting.app

    /// The battle cards' UI art in a style. Chosen Flat, the cards use no Rexard art either; without the skins' art
    /// they keep theirs.
    static func cardArt(_ style: SkinStyle, pieces: CardArtPieces) -> CardArtPieces {
        style == .flat ? CardArtPieces(folder: nil) : pieces
    }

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
        catalog.offersStyle(in: art(in: data))
    }

    /// The game whose skin a system wears.
    static func game(of system: GameSystem) -> SkinGame {
        system == .starfinder ? .starfinder : .pathfinder
    }
}

extension DataLocation {
    /// The painted skins' art.
    public var skinArt: URL { folder.appendingPathComponent("SkinArt", isDirectory: true) }
}

extension View {
    /// The skin of the system shown, by this device's style, for everything inside, the sheets presented there
    /// included.
    func appSkin() -> some View { modifier(AppSkinModifier()) }
}

private struct AppSkinModifier: ViewModifier {
    @Environment(CatalogStore.self) private var store
    @AppStorage(AppSkins.style) private var style

    func body(content: Content) -> some View {
        content.environment(\.skin, AppSkins.catalog.skin(style, for: AppSkins.game(of: store.system),
                                                          art: AppSkins.art(in: store.data)))
    }
}

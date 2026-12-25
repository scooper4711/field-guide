import Bestiary
import CoreGraphics
import FieldGuideKit
import Foundation

/// The art of a creature or an item: chosen in another app, or matched by name.
extension ArtModel {
    /// The creature's art, at most `maxPixels` on its long side; nil when it has none that can be drawn.
    public func picture(forCreature key: String, maxPixels: Int) async -> CGImage? {
        for art in art(forCreature: key) {
            if let picture = await picture(of: art, maxPixels: maxPixels) { return picture }
        }
        return nil
    }

    /// Whether the creature has art, without loading it. Art that isn't on this device yet counts; art whose PDF is
    /// missing doesn't.
    func hasArt(forCreature key: String) -> Bool {
        !art(forCreature: key).isEmpty
    }

    /// Names the art the creature shows now, so a view showing it draws it again when another app chooses
    /// different art (R6.6).
    public func artChoiceTag(forCreature key: String) -> String {
        creatureLibrary.choices[key].map { String(describing: $0) } ?? "matched"
    }

    /// Where a creature's picture comes from.
    private enum CreatureArtSource {
        case file(URL)
        case library(UUID)
    }

    /// The creature's art, best first: the art chosen for it in Turnkeeper or Pawn Shop (R3.4), then, for when that
    /// can't be drawn, the art matched by its name.
    private func art(forCreature key: String) -> [CreatureArtSource] {
        [chosenArt(forCreature: key), matched(key).portrait.map(CreatureArtSource.library)].compactMap(\.self)
    }

    private func chosenArt(forCreature key: String) -> CreatureArtSource? {
        switch creatureLibrary.choices[key] {
        case .custom(let id):
            return creatureLibrary.customFiles[id].map(CreatureArtSource.file)
        case .library(let id):
            // Art the catalog doesn't know counts: another app may have just added it, or the catalog isn't read yet.
            let isMissing = catalog.art.first { $0.id == id }?.isAvailable == false
            return isMissing ? nil : .library(id)
        case nil:
            return nil
        }
    }

    private func picture(of art: CreatureArtSource, maxPixels: Int) async -> CGImage? {
        switch art {
        case .file(let file): await Self.picture(in: file, maxPixels: maxPixels)
        case .library(let id): await libraryPicture(id: id, maxPixels: maxPixels)
        }
    }

    /// The creature's art as PNG, for entry pages.
    public func png(forCreature key: String, maxPixels: Int) async -> Data? {
        await picture(forCreature: key, maxPixels: maxPixels).flatMap(Self.png(of:))
    }

    /// The item's art from the user's item decks, at most `maxPixels` on its long side; nil when it has none that
    /// can be drawn.
    public func picture(forItem item: ItemArtPath, maxPixels: Int) async -> CGImage? {
        let game: Game = item.system == .starfinder ? .starfinder : .pathfinder
        guard let id = matcher.art(forItemNamed: item.name, game: game).portrait else { return nil }
        return await libraryPicture(id: id, maxPixels: maxPixels)
    }

    /// The item's art as PNG, for entry pages.
    public func png(forItem item: ItemArtPath, maxPixels: Int) async -> Data? {
        await picture(forItem: item, maxPixels: maxPixels).flatMap(Self.png(of:))
    }

    /// The missing PDFs a creature's art needs: the chosen art's, else the art matched by name's; empty when it has
    /// art or never had any.
    public func missingSources(forCreature key: String) -> [String] {
        chosenArtMissingSources(key) ?? matched(key).missingSources
    }

    /// The missing PDFs the art chosen for the creature needs, empty when it can be drawn; nil when there is no
    /// choice or the chosen art is gone, so the art matched by name stands in.
    private func chosenArtMissingSources(_ key: String) -> [String]? {
        switch creatureLibrary.choices[key] {
        case .custom(let id):
            guard let file = creatureLibrary.customFiles[id], FileManager.default.fileExists(atPath: file.path)
            else { return nil }
            return []
        case .library(let id):
            guard let art = catalog.art.first(where: { $0.id == id }) else { return nil }
            return art.isAvailable ? [] : art.sourceTitles
        case nil:
            return nil
        }
    }

    private func matched(_ key: String) -> MatchedArt {
        if let custom = creatureLibrary.creatures[key] {
            return matcher.art(forCreatureNamed: custom.name, game: custom.game, isRemastered: true)
        }
        guard let entry = bestiary.entry(key) else { return .none }
        return matcher.art(forCreatureNamed: entry.name, game: entry.game, isRemastered: entry.source.isRemastered)
    }
}

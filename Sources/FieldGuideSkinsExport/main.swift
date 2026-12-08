import FieldGuideSkins
import Foundation
import PaintedSkins

/// Writes Field Guide's skins as data (tabletop-kit's skin data format) for Field Guide on Android:
/// `FieldGuideSkinsExport <file>`, which the import runs as `Generated/SkinArt/skins.json`.
let arguments = CommandLine.arguments.dropFirst()
guard arguments.count == 1, let path = arguments.first else {
    FileHandle.standardError.write(Data("Usage: FieldGuideSkinsExport <skins.json>\n".utf8))
    exit(64)
}
do {
    try FieldGuideSkinTables.catalog.encodedData().write(to: URL(fileURLWithPath: path), options: .atomic)
} catch {
    FileHandle.standardError.write(Data("Writing the skins to \(path) failed: \(error)\n".utf8))
    exit(1)
}

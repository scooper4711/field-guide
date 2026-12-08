import PaintedSkins

extension SkinSlot {
    /// An entry's name over its page.
    public static let heading = SkinSlot(rawValue: "fieldGuideHeading")
}

/// Field Guide's skins: the kit's tables with its levels, and a name plate in Starship. A module of its own, so the
/// import can write them for Field Guide on Android (`FieldGuideSkinsExport`) without the app's views.
public enum FieldGuideSkinTables {
    public static let catalog = SkinCatalog(tables: [
        .parchment.adding(.levels), .starship.adding(.levels).adding(starship)
    ])

    private static let starship: [SkinSlot: SkinFace] = [
        .heading: SkinFace([SkinLayer(.piece("starship-row-selected"), caps: .all(0.3))], ground: 0x3C9DAC,
                           ink: .only(0x041A24))
    ]
}

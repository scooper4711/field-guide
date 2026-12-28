import AppNotices
import CreatureIcons
import Foundation

extension AboutInfo {
    /// Field Guide's About screen, with the licenses the import copied into `Generated/Licenses`.
    static var fieldGuide: AboutInfo {
        fieldGuideNotices.licensed(by: DataLocation.standard.folder.appendingPathComponent("Licenses"))
    }

    // A literal URL that is known to parse.
    // swiftlint:disable force_unwrapping
    /// The privacy policy, for About and the Mac's Help menu. The menu takes it from here, since `fieldGuide` reads
    /// the license files each time.
    static let fieldGuidePrivacyURL = URL(string: "https://github.com/scooper4711/field-guide/blob/main/PRIVACY.md")!
    // swiftlint:enable force_unwrapping

    /// The notices and credits, which match the README's Paizo notices.
    private static let fieldGuideNotices = AboutInfo(
        appName: "Field Guide",
        tagline: "An unofficial, free, offline compendium browser for Pathfinder and Starfinder.",
        credits: [
            "Compendium text comes from the pf2e system for Foundry VTT and is used under the ORC License and the "
                + "Open Game License 1.0a.",
            "The deities' religious symbols are from Paizo's Community Use Package, used under the Community Use "
                + "Policy.",
            "The Pathfinder Society and Starfinder Society emblems are trademarks of Paizo Inc.",
            "Item and spell icons and the battle cards' parchment, frames and panels are Rexard game dev assets, "
                + "used under license.",
            "The Roboto Condensed font is by Google, used under the Apache License 2.0, and the Gelasio font by the "
                + "Gelasio Project Authors, used under the SIL Open Font License 1.1.",
            "The action icons are Paizo's Pathfinder-Icons font, used unaltered under the Paizo Compatibility "
                + "License.",
            CreatureIcon.credit
        ],
        // A literal URL that is known to parse.
        // swiftlint:disable:next force_unwrapping
        contactURL: URL(string: "https://github.com/scooper4711/field-guide/issues")!,
        privacyURL: fieldGuidePrivacyURL
    )
}

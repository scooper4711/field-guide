// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FieldGuide",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "FieldGuideKit", targets: ["FieldGuideKit"]),
        .library(name: "FieldGuideUI", targets: ["FieldGuideUI"]),
        .executable(name: "FieldGuide", targets: ["FieldGuide"]),
        .executable(name: "FieldGuideImport", targets: ["FieldGuideImport"]),
        .executable(name: "FieldGuideLoreSurvey", targets: ["FieldGuideLoreSurvey"]),
        .executable(name: "FieldGuideLorespire", targets: ["FieldGuideLorespire"])
    ],
    dependencies: [
        .package(url: "https://github.com/scooper4711/tabletop-kit.git", from: "1.71.0")
    ],
    targets: [
        .target(name: "FieldGuideKit", dependencies: [.product(name: "Bestiary", package: "tabletop-kit")]),
        .target(name: "SourcebookLore", dependencies: [
            .product(name: "ArtExtraction", package: "tabletop-kit"),
            .product(name: "PDFKitSafety", package: "tabletop-kit"),
            .product(name: "PageFonts", package: "tabletop-kit")
        ], resources: [.process("Resources")]),
        .executableTarget(name: "FieldGuideLoreSurvey",
                          dependencies: ["SourcebookLore", "SourcebookLoreTestSupport", "FieldGuideKit"]),
        .target(name: "CompendiumImport", dependencies: [
            "FieldGuideKit", "LorespireImport", .product(name: "Bestiary", package: "tabletop-kit"),
            .product(name: "CreatureImport", package: "tabletop-kit"),
            .product(name: "SourceAttribution", package: "tabletop-kit")
        ]),
        .executableTarget(name: "FieldGuideImport", dependencies: [
            "CompendiumImport", .product(name: "CreatureImport", package: "tabletop-kit")
        ]),
        .target(name: "LoreSync", dependencies: ["SourcebookLore"]),
        .target(name: "LorespireImport"),
        .executableTarget(name: "FieldGuideLorespire", dependencies: ["LorespireImport"]),
        .target(name: "FieldGuideSkins", dependencies: [
            .product(name: "PaintedSkins", package: "tabletop-kit")
        ]),
        .executableTarget(name: "FieldGuideSkinsExport", dependencies: ["FieldGuideSkins"]),
        .target(name: "FieldGuideUI", dependencies: [
            "FieldGuideKit", "FieldGuideSkins", "SourcebookLore", "LoreSync",
            .product(name: "BattleCards", package: "tabletop-kit"),
            .product(name: "Bestiary", package: "tabletop-kit"), .product(name: "CreatureArt", package: "tabletop-kit"),
            .product(name: "CreatureIcons", package: "tabletop-kit"),
            .product(name: "AppNotices", package: "tabletop-kit"),
            .product(name: "PaintedSkins", package: "tabletop-kit"),
            .product(name: "ArtPieces", package: "tabletop-kit"),
            .product(name: "SharedLibraries", package: "tabletop-kit"),
            .product(name: "TablesideShared", package: "tabletop-kit"),
            .product(name: "TablesideSync", package: "tabletop-kit"),
            .product(name: "TablesideSyncUI", package: "tabletop-kit")
        ], resources: [.process("Resources")]),
        .executableTarget(name: "FieldGuide", dependencies: ["FieldGuideUI"]),
        .testTarget(name: "FieldGuideKitTests", dependencies: [
            "FieldGuideKit", .product(name: "Bestiary", package: "tabletop-kit")
        ]),
        .target(name: "SourcebookLoreTestSupport", dependencies: [
            "SourcebookLore", .product(name: "ArtExtractionTestSupport", package: "tabletop-kit")
        ]),
        .testTarget(name: "SourcebookLoreTests", dependencies: ["SourcebookLore", "SourcebookLoreTestSupport"]),
        .testTarget(name: "FieldGuideLoreSurveyTests", dependencies: ["FieldGuideLoreSurvey", "SourcebookLore"]),
        .testTarget(name: "LoreSyncTests", dependencies: ["LoreSync", "SourcebookLore"]),
        .testTarget(name: "CompendiumImportTests", dependencies: [
            "CompendiumImport", "LorespireImport", .product(name: "Bestiary", package: "tabletop-kit"),
            .product(name: "CreatureImport", package: "tabletop-kit"),
            .product(name: "SourceAttribution", package: "tabletop-kit")
        ]),
        .testTarget(name: "LorespireImportTests", dependencies: ["LorespireImport"]),
        .testTarget(name: "FieldGuideSkinsTests", dependencies: [
            "FieldGuideSkins", .product(name: "PaintedSkins", package: "tabletop-kit")
        ]),
        .testTarget(name: "FieldGuideUITests", dependencies: [
            "FieldGuideUI", "FieldGuideKit", "SourcebookLore", "SourcebookLoreTestSupport",
            .product(name: "Bestiary", package: "tabletop-kit"), .product(name: "CreatureArt", package: "tabletop-kit"),
            .product(name: "CreatureIcons", package: "tabletop-kit"),
            .product(name: "SharedLibraries", package: "tabletop-kit"),
            .product(name: "TablesideShared", package: "tabletop-kit"),
            .product(name: "ArtExtractionTestSupport", package: "tabletop-kit")
        ])
    ]
)

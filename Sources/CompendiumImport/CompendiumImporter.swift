import CreatureImport
import FieldGuideKit
import Foundation
import LorespireImport
import SourceAttribution

/// Where the importer reads from and writes to.
public struct ImportOptions: Sendable {
    public var paths: FoundryPaths
    /// The user's Rexard packs, whose pictures stand in for Foundry's icons; nil for no icons.
    public var rexardPacks: URL?
    /// Rexard files by Foundry path or entry id, for icons the rules pick badly.
    public var iconOverrides: [String: String] = [:]
    /// The table of icon matches (`IconMatch.table(_:)`): read for Foundry icons not on this machine and
    /// rewritten after an import with the Rexard packs; nil for none.
    public var iconMatchesFile: URL?
    /// The deities' religious symbols from the Community Use Package; none unless set.
    public var religiousSymbols = ReligiousSymbols()
    /// Paizo's Pathfinder-Icons font for the action icons, copied unaltered; nil (or a missing file) for none.
    public var actionIconsFont: URL?
    /// A download of the Organized Play guides (`FieldGuideLorespire`); nil to leave them out.
    public var lorespire: URL?
    /// The Rexard pictures for the guides' entries; none unless set.
    public var lorespireIcons = LorespireIcons()
    /// The books the battle cards' creatures come from, with how often (`BestiaryImporter`'s report): the license
    /// notices credit them too.
    public var creatureBooks: [String: Int] = [:]
    /// The credits of the books for the license notices: Tabletop Kit's catalog unless set.
    public var bookCredits: @Sendable () throws -> SourceCatalog = { try SourceCatalog.bundled() }
    public var output: URL
    /// Where the import keeps what the app doesn't need: the Rexard hash cache and `icon-map.tsv`. The output
    /// goes into the app whole.
    public var workFolder: URL

    public init(paths: FoundryPaths, output: URL, workFolder: URL) {
        self.paths = paths
        self.output = output
        self.workFolder = workFolder
    }
}

/// Reads both systems' packs and writes `catalog.sqlite`, the license notices, the images, the fonts and
/// `import-report.md`.
public struct CompendiumImporter {
    public let options: ImportOptions

    public init(options: ImportOptions) {
        self.options = options
    }

    public func run() throws -> ImportReport {
        let repository = options.paths.repository
        let parentheses = ParenthesisTraits(documents: try documents(scanner: PackScanner(repository: repository)))
        let documents = parentheses.documents
        let localizer = try Localizer(languageDirectory: repository.appendingPathComponent("static/lang"))
        let glossary = parentheses.registered(in: TraitGlossary(repository: repository, localizer: localizer))
        let journals = GameSystem.allCases.map { GMScreen.read(repository: repository, system: $0) }
        let journalPages = journals.flatMap(\.pages)
        let details = JournalDetails(pages: journalPages, documents: documents)
        let links = Self.links(documents: documents, pages: journalPages, details: details, parentheses: parentheses)
        let enricher = Enricher(localizer: localizer, links: links,
                                embeds: EmbedIndex(documents: documents, glossary: glossary))
        let images = ImageCollector(icons: IconMap(documents: documents, sources: try iconSources()),
                                    packs: options.rexardPacks, output: options.output.appendingPathComponent("Images"))
        images.symbols = options.religiousSymbols
        let context = PageContext(enricher: enricher, links: links, glossary: glossary, images: images)
        context.traitEntries = parentheses.entryLinks(
            among: ParenthesisTraits.candidates(documents: documents, pages: details.entries), glossary: glossary)
        let builder = PageBuilder(context: context)
        try FileManager.default.createDirectory(at: options.output, withIntermediateDirectories: true)
        let rows = details.attaching(to: documents.map(builder.row(for:)), context: context)
            + Self.journalRows(details: details, context: context) + (try organizedPlayRows(images: images))
        let notices = try creditBooks(of: rows)
        let traits = traitRows(rows, glossary: glossary, enricher: enricher)
        try CatalogWriter.write(rows, traits: traits, to: options.output.appendingPathComponent("catalog.sqlite"))
        try copyFonts()
        try writeIconTables(images.icons, documents: documents)
        let report = ImportReport(rows: rows, enricher: enricher, images: images,
                                  unplacedJournals: journals.map(\.unplaced), withoutBook: notices.withoutBook)
        try report.write(to: options.output.appendingPathComponent("import-report.md"))
        return report
    }

    /// Writes the license notices for the rows' books. It comes before the catalog, which a book without credits
    /// leaves as it was.
    private func creditBooks(of rows: [EntryRow]) throws -> SourceNotices {
        let notices = SourceNotices(rows: rows, creatureBooks: options.creatureBooks)
        try notices.write(to: options.output, catalog: try options.bookCredits())
        return notices
    }

    /// Every entry by the ways Foundry links to it: the documents, also by their names before `parentheses` renamed
    /// them, and the journal pages.
    private static func links(documents: [SourceDocument], pages: [JournalPage], details: JournalDetails,
                              parentheses: ParenthesisTraits) -> LinkIndex {
        var links = LinkIndex(documents: documents)
        pages.forEach { links.add($0, target: details.linkTarget(of: $0)) }
        parentheses.register(in: &links)
        return links
    }

    /// The Organized Play guides' entries, with their images and licenses written; none without a download.
    private func organizedPlayRows(images: ImageCollector) throws -> [EntryRow] {
        guard let folder = options.lorespire else { return [] }
        var guides = OrganizedPlay(library: LorespireLibrary(folder: folder))
        let icons = options.lorespireIcons
        if let packs = options.rexardPacks { try icons.check(in: packs) }
        guides.icon = { entry in icons.file(forPage: entry.page, part: entry.part).map(images.rexardIcon) ?? "" }
        return Self.showingCategoryIcons(try guides.importing(into: options.output), images: images)
    }

    /// Each entry's icon and why, in the work folder, and the matches to keep for machines without the Foundry
    /// app, when the Rexard packs were there to match against.
    private func writeIconTables(_ icons: IconMap, documents: [SourceDocument]) throws {
        try FileManager.default.createDirectory(at: options.workFolder, withIntermediateDirectories: true)
        try icons.table(of: documents).write(to: options.workFolder.appendingPathComponent("icon-map.tsv"),
                                             atomically: true, encoding: .utf8)
        if let url = options.iconMatchesFile, options.rexardPacks != nil {
            try IconMatch.table(icons.matches).write(to: url, atomically: true, encoding: .utf8)
        }
    }

    /// The journal pages that are entries of their own, and the area diagrams, which the GM Screen links to.
    private static func journalRows(details: JournalDetails, context: PageContext) -> [EntryRow] {
        let diagrams = AreaDiagrams().rows()
        let areas = Dictionary(diagrams.map { ($0.system, $0.id) }, uniquingKeysWith: { first, _ in first })
        let pages = details.entries.map { GMScreen.row($0, context: context, areasEntry: areas[$0.system]) }
        return showingCategoryIcons(pages + diagrams, images: context.images)
    }

    /// The rows, those without an image showing their category's icon: journal pages have no icon of their own.
    static func showingCategoryIcons(_ rows: [EntryRow], images: ImageCollector) -> [EntryRow] {
        rows.map { row in
            guard row.image.isEmpty else { return row }
            var shown = row
            shown.image = images.icon(of: row.category)
            return shown
        }
    }

    /// The Rexard packs' pictures, hashed, with the overrides and the saved matches.
    private func iconSources() throws -> IconSources {
        let rexard = options.rexardPacks.map {
            RexardIcons.load(folder: $0, cache: options.workFolder.appendingPathComponent("rexard-hashes.json"))
        }
        return IconSources(paths: options.paths, rexard: rexard, overrides: options.iconOverrides,
                           savedMatches: try options.iconMatchesFile.map(IconMatch.matches(in:)) ?? [:])
    }

    /// Both systems' documents, with the Pathfinder ones the Starfinder build copies into its packs.
    private func documents(scanner: PackScanner) throws -> [SourceDocument] {
        let pathfinder = try scanner.packs(of: .pathfinder).flatMap(scanner.documents(in:))
        let starfinderPacks = try scanner.packs(of: .starfinder)
        let starfinder = starfinderPacks.flatMap(scanner.documents(in:))
        let copies = StarfinderDuplicates(repository: options.paths.repository)
            .copies(of: pathfinder, into: starfinderPacks)
        return pathfinder + starfinder + copies
    }

    /// A page for each trait the entries show that has a description.
    private func traitRows(_ rows: [EntryRow], glossary: TraitGlossary,
                           enricher: Enricher) -> [CatalogWriter.TraitRow] {
        var seen: Set<String> = []
        var result: [CatalogWriter.TraitRow] = []
        for row in rows {
            for slug in row.traitSlugs where seen.insert("\(row.system.rawValue).\(slug)").inserted {
                guard let description = glossary.description(of: slug, in: row.system) else { continue }
                let label = glossary.label(of: slug, in: row.system)
                let html = "<header class=\"entry-header\"><div><h1>\(HTML.escape(label))</h1>"
                    + "<p class=\"subtitle\">Trait</p></div></header><section class=\"description\">"
                    + "\(enricher.enrich(description.hasPrefix("<") ? description : "<p>\(description)</p>"))</section>"
                result.append(.init(system: row.system, slug: slug, label: label, html: html))
            }
        }
        return result
    }

    /// Foundry's text fonts and the Pathfinder-Icons action font, for the entry pages. The pf2e action font
    /// that Pathfinder-Icons replaced is removed.
    private func copyFonts() throws {
        let fonts = options.paths.repository.appendingPathComponent("static/fonts")
        let destination = options.output.appendingPathComponent("Fonts")
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: destination.appendingPathComponent("pathfinder-2e-actions.woff2"))
        let wanted = try FileManager.default.contentsOfDirectory(atPath: fonts.path).filter {
            $0.hasSuffix(".woff2") && ($0.hasPrefix("gelasio") || $0.hasPrefix("roboto-condensed"))
        }
        var sources = wanted.map { fonts.appendingPathComponent($0) }
        if let font = options.actionIconsFont, FileManager.default.fileExists(atPath: font.path) {
            sources.append(font)
        }
        for source in sources {
            let target = destination.appendingPathComponent(source.lastPathComponent)
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.copyItem(at: source, to: target)
        }
    }
}

/// What an import produced, and what it could not convert.
public struct ImportReport {
    public let counts: [String: Int]
    public let unconverted: [String: Int]
    public let unresolvedLinks: [String: Int]
    /// Journals no rule places, with their page counts; their pages are left out.
    public let unplacedJournals: [String: Int]
    /// How many entries got their icon by each rule.
    public let iconRules: [String: Int]
    /// The Foundry icons of entries left without one, with how many entries use each.
    public let unresolvedIcons: [String: Int]
    /// How many entries of each category name no book, so the license notices credit none for them.
    public let withoutBook: [String: Int]
    /// How many creatures of each system have no family, so their icon is the paw.
    public let withoutFamily: [String: Int]
    public let withImages: Int
    public let total: Int

    init(rows: [EntryRow], enricher: Enricher, images: ImageCollector, unplacedJournals: [[String: Int]] = [],
         withoutBook: [String: Int] = [:]) {
        self.unplacedJournals = unplacedJournals.reduce(into: [:]) { $0.merge($1) { first, _ in first } }
        self.withoutBook = withoutBook
        counts = Dictionary(grouping: rows) { "\($0.system.title) \($0.category.title)" }.mapValues(\.count)
        unconverted = enricher.unconverted
        unresolvedLinks = enricher.unresolvedLinks
        iconRules = Dictionary(uniqueKeysWithValues: images.icons.counts.map { ($0.key.rawValue, $0.value) })
        unresolvedIcons = images.icons.unresolved
        let strangers = rows.filter { $0.category == .bestiary && $0.facets[.creatureFamily, default: []].isEmpty }
        withoutFamily = Dictionary(grouping: strangers, by: \.system.title).mapValues(\.count)
        withImages = rows.filter { !$0.image.isEmpty }.count
        total = rows.count
    }

    public var summary: String {
        let unresolved = unresolvedLinks.values.reduce(0, +)
        return "Imported \(total) entries (\(withImages) with images); \(unresolved) unresolved links, "
            + "\(unresolvedIcons.values.reduce(0, +)) entries without icons."
    }

    func write(to url: URL) throws {
        try markdown.write(to: url, atomically: true, encoding: .utf8)
    }

    public var markdown: String {
        var lines = ["# Import report", "", summary, "", "## Entries", ""]
        lines += counts.sorted { $0.key < $1.key }.map { "- \($0.key): \($0.value)" }
        lines += ["", "## Entries that name no book", ""] + Self.top(withoutBook)
        lines += ["", "## Creatures without a family", ""] + Self.top(withoutFamily)
        lines += ["", "## Unconverted enrichers", ""] + Self.top(unconverted)
        lines += ["", "## Unresolved links (most frequent)", ""] + Self.top(unresolvedLinks)
        lines += ["", "## Journals no rule places (left out)", ""] + Self.top(unplacedJournals)
        lines += ["", "## Icons by rule", ""] + Self.top(iconRules)
        lines += ["", "## Foundry icons left without a Rexard icon", ""] + Self.top(unresolvedIcons)
        return lines.joined(separator: "\n") + "\n"
    }

    private static func top(_ counts: [String: Int], limit: Int = 50) -> [String] {
        counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.prefix(limit).map { "- \($0.key): \($0.value)" }
    }
}

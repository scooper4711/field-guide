# Field Guide: design

A SwiftPM package with an Xcode project for the iPad, in the style of Turnkeeper.

## Targets
- `FieldGuideKit` (iOS, macOS): the catalog model and its SQLite store. `GameSystem` (pf2e, sf2e),
  `EntryCategory` (not `Category`, which clashes with an Objective-C type), `EntrySummary` (what lists and filters need), `Catalog` (reads the database), `EntryQuery`
  (search text, filters and sort, applied in memory), `FacetOptions` (the filter options of a list). A facet's
  `offersAllOrAny` says whether All/Any applies; `EntryQuery.requiresAll(_:)` reads the user's choice, else the
  facet's default. `FacetControl.kind(valueCount:)` picks pills, a menu or a token field (`ordered` puts the fields last;
  `LevelBounds` gives each end of the level range the levels it may take), the field being `FacetTokenField`, whose
  `suggestions` put values starting with the typed text before those containing it).
- `CompendiumImport` (macOS): reads the pf2e repository and writes the database and images. Code that
  Turnkeeper's `FoundryImport` already proved (JSON access, pack manifests, enricher scanning, the
  Foundry art mapping) is adapted rather than shared, so the two apps change independently.
- `FieldGuideImport`: the command-line importer.
- `FieldGuideUI` (iOS, macOS): the SwiftUI app. It uses Tabletop Kit's `BattleCards`, `Bestiary` and
  `CreatureArt`; `FieldGuideImport` uses its `CreatureImport`.
- `FieldGuide`: the Mac app, built into `Field Guide.app` by `scripts/build-app.sh`; the iPad and iPhone app lives
  in `ios/FieldGuide.xcodeproj` (scheme FieldGuide-iPad, device family 1,2) and includes `Generated/` as a folder of resources.

## Import
- `PackScanner` reads `system.pf2e.json` and `system.sf2e.json` for each Item and Actor pack's folder and
  link name (`spells` is linked as `spells-srd`). Every document is read once.
- `StarfinderDuplicates` adds the Pathfinder documents that `build/duplicates.json` tells the Starfinder build
  to copy into its packs (conditions, basic actions, many spells and feats), with the listed Starfinder
  publication, so Starfinder links to them resolve.
- `CategoryMapper` assigns a category by document type: `action`; `npc` (Bestiary); `campaignFeature`;
  the physical item types (Equipment); `feat`; `hazard`; `spell`; `condition` and everything in a
  `conditions` pack; `ancestry`, `heritage`, `background`, `class`, `deity`. Effects, macros, journals,
  tables, vehicles and characters are skipped.
- `GMScreen` reads `packs/<system>/journals/*.json`: each page with more than a line of text becomes an entry
  with ID `Compendium.<system>.journals.JournalEntry.<journal>.JournalEntryPage.<page>`. A GM Screen page's
  section is the last level-1 page before it in sort order; the other journals' pages go where
  `JournalPlacement` puts them: Archetypes and Domains are categories of their own, and the Ancestries and Classes
  journals' pages are Details or guides (below). The Remaster Changes and Hero Point Deck journals are skipped
  (`JournalPlacement.skippedFiles`), so links to their pages are unresolved and read as plain text. A journal no
  rule places is left out and listed in the import report. Relative links
  (`@UUID[.<page>]`) are made absolute before enriching, and `LinkIndex` resolves page links (ignoring
  `#anchors`).
- `RulesDiagrams` inserts the inline SVG diagrams (`DetectionDiagram`, `CounteractDiagram`) after an anchor
  passage in the Detecting Creatures and Counteracting pages, when the page's text contains it.
- `JournalDetails` makes each page of the Ancestries and Classes journals the Details of the ancestry or class
  of the same name in its system: the row's `details` column (also searched), with links to the page leading to
  `entry:<id>#details` (`EntryLink`). Pages without such an entry are guides
  (`JournalPlacement.guides`): Index and Standardized Ancestry Feats are Ancestries entries, Versatile Heritages a
  Heritages entry, Draconic Sorcerer Bloodlines and Draconic Connections Classes entries. An entry's `sort_name`
  column, when it differs from its name, orders the list (`Catalog.summaries`): a key starting with a space puts a
  guide first, and the Draconic pages are keyed to follow the Sorcerer.
- `AreaGeometry` lists the squares an area covers, by the rules: a square counts when the squares moved to reach
  its far side, `max + min / 2` (rounded down), times 5 feet is within the area's size. Bursts start at a grid
  corner, emanations at the edges of the creature's space, reach likewise except that 10-foot reach takes every
  square within 2 (the corners too), diagonal cones at its corner, orthogonal cones at the middle of its side (a
  square counts when its column is no farther out than its row), and lines take the squares a ray from a corner
  passes through, within the burst of the same size.
- `AreaDiagrams` draws each kind as an inline `<svg>` in a `<figure>`: each square shaded by the smallest size that
  covers it (`area-1`…`area-5` in order of size, colored by `entry.css` for light and dark mode), the grid, an
  outline along the edge of each size (`outline-1`…`outline-5`: darker than its color, lighter in dark mode;
  clipped to its own squares so it lies inside its size and never overlaps a neighbor's; shaded squares draw their
  grid lines in a neutral tint, so only the outlines carry color), the origin (a dot, labeled in a left margin for
  the lines, or the creature's space lettered M, L or H) and a key.
- `LinkIndex` maps every imported document's `Compendium.<system>.<pack>.Item|Actor.<id or name>` to its
  ID, so links can be checked and rewritten.
- A creature's gear in its Items line and its spells link to the compendium entry each was copied from
  (`PageContext.link(copyOf:name:)`: `_stats.compendiumSource`, else `flags.core.sourceId`). A Strike's traits link
  to their trait pages where the glossary describes them (`TraitsHTML.link`; a trait without a description takes the
  one that goes by the same name, `TraitGlossary.describedSlug`); range text stays plain. Every
  `trait:` link on a page adds its slug to the row's `traitSlugs` (`HTML.traitLinks`), so its trait page is written.
- `Enricher` replaces `@UUID`, `@Check`, `@Damage`, `@Template`, `@Localize`, `@Embed` and `[[/r …]]` in
  description HTML. A link to an imported entry becomes `<a href="entry:<id>">`; any other becomes its
  label. Checks and damage are wrapped in spans for styling. Formulas in damage and inline rolls go through
  Tabletop Kit's `FormulaWording` with the values `PageBuilder` passes: the entry's `level.value` as
  `@item.level` and `@item.rank`, and on creature pages the creature's level as `@actor.level`
  (`CreatureBlock.values`). A pf2e label still wins, and a damage type the player chooses is left out. Last, `ActionGlyphs` rewrites Foundry's
  `<span class="action-glyph">` (the pf2e action font's letters 1–3, A, D, T, F and R in either case, or ranges
  such as "1 - 3") as one span per icon holding Paizo's Pathfinder-Icons code point (Tabletop Kit's
  `ActionIcons`), with separators left as text, since that font draws letters and hyphens blank. The entry
  pages' own glyphs (`HTML.actionGlyph`) go through the same conversion. The import copies the font unaltered
  from the `Artwork` submodule (`--artwork`) into `Generated/Fonts`; `entry.css` sets it at 0.97em, 0.075em
  below the baseline, matching the pf2e action font it replaced.
- `PageBuilder` writes each entry's HTML body: a header (name, type and level), traits, a details block
  for the entry's kind (`DetailLines`), then the enriched description. Creatures and hazards use
  `CreatureBlock` and `HazardBlock`, which follow Turnkeeper's parsers for senses, skills, defenses, Strikes and
  spellcasting.
- `FacetExtractor` records each entry's filter values: level, rarity, traits, source title and the
  category's own facets as a JSON object. A deity without a sanctification gets the value None; one without an
  attribute, skill or favored weapon (mostly philosophies) has no value for it. A creature's `creatureFamily` is no
  filter: it holds Tabletop Kit's `CreatureFamily` names from narrow to broad (`["troll", "humanoid"]`), worked out
  from the trait slugs, and is left out when no trait says what the creature is. A reader takes the first name it
  knows; the import report counts the creatures without one. A deity's subtitle is its
  kind: Deity, Pantheon, Covenant or Philosophy.
- `FoundryPaths` resolves Foundry paths (`systems/<system>/…` → the repository's `static/`, `icons/…` →
  the Foundry app's `public/icons`); module paths are not resolved, since module art is Paizo's.
- `RexardIcons` hashes every PNG in the Rexard packs (256-bit difference hash, gray, over black, whole and
  at 12 crops, since Foundry crops some icons), cached by size and date in the import's work folder (`.build/field-guide-import`, since `Generated` goes into
  the app whole).
  `IconMap` picks each entry's icon: overrides, then the nearest Rexard picture to its Foundry icon (hashed
  over black and over white) within 12 bits, then its base item's (`system.baseItem` equal to an item's
  slug), then `LearnedIcons`: the most common icon among matched entries of the category sharing its
  weapon/armor group, consumable category or type for items, a trait (traditions count for spells) for
  the rest, each needing 3 entries of which more than a third show the icon. Items also learn by trait (rarity
  left out), between consumable category and type; of several traits, the one whose items agree most decides.
  Overrides by learned key win over the counts. Then, for items only, the same keys with no agreement needed
  (`similar item`: a potion whose potions show different bottles still gets a bottle); then `CategoryIcons`:
  the `category:<category>` override, else the category's most common matched icon over both systems (a tie
  goes to the first path). Journal pages and area diagrams have no Foundry icon, so the importer gives them
  their category's icon (`showingCategoryIcons`). The import writes `icon-map.tsv` there (entry, Foundry icon,
  Rexard file, rule, distance) and counts per rule in `import-report.md`.
- `SourceNotices` counts the entries of each book, adds the books of the battle cards' creatures and their items
  (`BestiaryImporter`, which therefore runs first), and has Tabletop Kit's `NoticeWriter` write the ORC and OGL notices
  into `Generated/Licenses`, naming every one (requirements R7.3). A book the kit's source catalog lacks fails the
  import, which lists them all and leaves `catalog.sqlite` as it was: the book is added to the kit first. Entries that
  name no book are counted by category in `import-report.md`.
- `ImageCollector` writes each chosen Rexard file once as a WebP of at most 256 pixels to
  `Generated/Images/rexard/<path in the packs>`. No Foundry or pf2e icon file is copied. A creature's or
  hazard's image is `creature/<system>.<pack link name>.<id>`, the bestiary key, drawn by the app; its
  `<img>` removes itself when the app has no art for it.
- `ReligiousSymbols` lists the PNGs in the Community Use Package's Religious Symbols folders by name
  (`--symbols`, `--starfinder-symbols`; default `~/git/tableside-toolkit/community-use-artwork/Community Use Package- …`).
  A deity takes the picture named as it is, or whose name starts with its name and a space ("Thamir Gixx"
  for Thamir), ignoring a leading "The "; Starfinder deities look in the Starfinder folder first.
  `ImageCollector` writes it as WebP to `Images/symbols/<system>/<name>.webp`, the deity's image in place of
  any Rexard icon, and `PageBuilder` puts it in the header as `<img class="symbol">`, in the top-right corner,
  instead of the art on the left.
- `FieldGuideImport` also runs Tabletop Kit's `BestiaryImporter` into `Generated/Creatures`, and
  `scripts/import.sh` runs `CardArtImport` to copy the Rexard card pieces into `Generated/CardArt`.
- `CatalogWriter` writes `Generated/catalog.sqlite`: table `entries` (id, system, category, name, level,
  subtitle, image, facets JSON, html, details, sort_name), table `traits` and an FTS5 table over name and text.
- Trait descriptions come from the language files through `traits.ts`, as in Turnkeeper, and are stored
  in table `traits` (system, slug, label, html).

## App
- `NavigationSplitView`: categories in the sidebar under the system switch, the entry list in the middle,
  the entry on the right. While the sidebar is hidden (`ColumnChoice.hidesSidebar`), the list's toolbar has the
  switch. The list loads every summary of the category once and filters in memory; text
  search uses the FTS table.
- `EntryWebView` shows an entry's HTML in a `WKWebView` with the app's stylesheet. A `WKURLSchemeHandler` for
  `fieldguide:` serves images from `Generated/Images`; `images/creature/<key>` as PNG drawn from the
  art store; and `images/item/…` (`ItemArtPath`: `item/<system>/<name>?fallback=<icon>`, the image the import
  gives equipment) as the item's art when the user's decks have it, else the icon file; both answered
  asynchronously (a request the web view stopped is not answered). `entry:` and `trait:` links are intercepted
  and pushed onto the entry's navigation stack.
- `ArtModel` (`@Observable`) wraps Tabletop Kit's `CreatureArtStore`, the `BestiaryStore` over
  `Generated/Creatures` and the `CardArtPieces` in `Generated/CardArt`. It matches art to creatures, and to items
  (`art(forItemNamed:game:)`), by name with `LibraryArtMatcher`, adds new PDFs from the watched folders at launch,
  and gives pages, thumbnails and cards their pictures and missing PDFs.
- Shared libraries (R6.5, R6.6, R8.4). `SharedLibraryOpening.open()` opens `SharedLibrary` in the App Group's
  `Tableside` folder for `.fieldGuide`, moves the app's own art library (`Application Support/Field Guide/Creature
  Art`) in with `moveIn(LibraryMove(app: .fieldGuide, artFolder:))`, and opens `CreatureArtStore(sharedLibraryIn:)`
  over the same folder. Without the group (an ad hoc Mac build, the tests) it opens `CreatureArtStore(folder:)`
  over the app's own library. When the move throws it does the same but keeps the `SharedLibrary`, so custom
  creatures and chosen art still show, and `ArtModel.message` says why. `ArtModel` keeps the
  `SharedLibrary` and reads it into `CreatureLibraryContents`: custom creatures with a stat block, decoded from the
  `creature` of Turnkeeper's `CustomCreature` in `record`, keyed `custom.<id>` and with
  `Creature.applying(name:size:)`; `creatureArt()` choices; and custom art's files. A creature's picture is its
  choice (a `custom` image file scaled with ImageIO, or a `library` entry from the art store), else the art
  matched by name, which also stands in when the chosen art is gone. `artChoiceTag(forCreature:)` is part of the
  thumbnails' task id and the card's `.id`, so they draw again when another app chooses different art. The change
  counter is read before the first read of the library; `startFollowingSharedLibrary()` observes
  `SharedLibraryChange` and asks `changes(since:)` what changed: the creature tables read the contents again, the art tables refresh the art catalog. The art
  catalog is read again once per burst of changes, and not during the app's own import. Going to the background
  closes the database (`closeSharedLibrary()`, R5.4 there) and ignores changes until the app is active again
  (`resumeSharedLibrary()`), which reads what changed meanwhile. The close runs in background time asked of iOS
  (`BackgroundTime`): closing writes the journal back into the database, and iOS kills an app suspended while it
  holds that file's lock.
- Library sync (R6.7 to R6.9), `ArtModel+CloudSync.swift`. `startCloudSync()` runs at launch only when the art
  library is the shared one (`SharedLibraryOpening.isShared`) and the build names `TablesideSyncContainer`: the
  Mac's `scripts/add-icloud-entitlements.sh` passes both containers (Field Guide's own first, for the iCloud Drive
  icon) to the kit's script, which writes the key; the iPad's `Info.plist` takes it and `TablesideSyncEnvironment`
  from `Signing.xcconfig` (Development for Debug). It starts `LibrarySync.start(app: .fieldGuide, ...)` once, with
  no zones of Field Guide's own, and again on `.CKAccountChanged` until one has started. The background closes it
  with the shared library, and the foreground opens it and sends what changed. When the art store draws no picture
  for library art, `libraryPicture(id:maxPixels:)` asks `PictureFetching.fetchPictures(named:)` (the `LibrarySync`,
  or a stand-in in tests) for `SharedLibrary.missingPictures(of:)`, at most once a minute per art until some arrive,
  and draws again; the kit notes pictures as shown when it draws them, for the cache's order. Sourcebooks ends with
  the kit's `SyncSettingsSection`. Measured 2026-11-24 on a full library: 10,650 pictures, 401 MB, 690 at the
  kit's 1,024-pixel cap, mostly Battle Card art, which the card draws at up to 1,600 px; the kit's cap is 2,048
  from 1.19.0, for at most about 207 MB more (field-guide#40).
  `ArtModel.customCreatures` (`EntrySummary`s, source "Custom", hazards "Complex", empty values left out) feeds `CatalogStore.addedEntries`, which merges
  them into the lists by name (`EntrySummary.merging`), into Search Everything (ahead of the catalog's text matches, as name matches), and into a
  list's text search by name; `CatalogStore.page` gives each an empty `EntryPage`, and `CreatureView.creatureKey(ofEntry:)` takes a
  `custom.` id as it is, so the page is a creature's (below).
- Sourcebooks shows watched folders and each PDF's folder by name, not by path, with tabletop-kit's
  `FolderName` (`TablesideShared`): Scrollkeeper's downloads read "Scrollkeeper ▸ <title folder>" with "On this
  Mac" or "On My iPad", in the App Group, its old Mac folder or an iPad app's Documents folder.
- On a page whose id is `Compendium.<system>.<pack>.Actor.<id>` and whose creature the import wrote, or a custom
  creature's, `creaturePage` (`CreaturePageBar`) shows the stat block in the web view, like an item's page, with a
  button floating over its lower right corner (the page ends in `CreaturePageBar.pageEnd`, 48 points of room, so
  its last line scrolls clear). The button shows for three seconds once the page's text is there
  (`CardButtonHint`, from `PagePointer.opened`; once a page, without a fade under Reduce Motion), after a tap on the page, which another tap undoes, or while a
  pointer is over the corner, as Photos' controls do, and always with VoiceOver, Switch Control or the Mac's
  `isFullKeyboardAccessEnabled` (Voice Control and iOS's Full Keyboard Access can't be detected: while the button
  is hidden, a clear 44-point element in its place carries its label and opens the card). View > Show Battle Card
  (Shift-Command-B) is published by `EntryDetailView`, above its navigation stack, while the top page is a
  creature's, since a page under a pushed one stays alive. After Back on the Mac the window has no focus, and the
  item stays disabled until something has it (a click on the page). It sets a pending request in
  `BattleCardRequests`, which only the page on top (`isPageOnTop`) takes, so a covered page updated late finds
  nothing to answer. The page's
  script (`PagePointer`) reports a tap off a link that didn't scroll, and a mouse in the corner's 120 points, to
  the `pagePointer` the modifier sets in the environment. Only when art is missing, the missing-art note shows
  below the page inside the painted screen. The button opens Tabletop Kit's `battleCardFullScreen`: the `BattleCard`, and `CardBack` around an
  `ArtPicture`. Each face gets the card art, glossary and an `ArtPictureLoader` over `ArtModel`
  (`cardEnvironment`), since on the Mac the card is drawn in the window's host, outside the page. The flag that
  shows it is the page's own `@State`. On the Mac the host draws the card once, as it opens, so art chosen in
  another app while it is open shows when it next opens. When the page has lore (from the
  user's books through `SourcebookModel.creatureLore(of:)`, else the Paizo Blog's `EntryPage.lore`, the
  `PageDescription` section the import writes after the stat block), a [Stats | Lore] picker switches to it;
  `CreatureView.card` keeps the raw value it had as the battle card's. A custom creature has no catalog page, so
  `CreaturePageHTML` (with `CreatureOffenseHTML` for abilities, Strikes and spells) writes one from its `Creature`
  at run time, in the import's order and classes (`CreatureBlock`, `HazardBlock`): header with its art
  (`fieldguide:///images/creature/custom.<id>`), trait tags linked where the catalog has the trait, then the stat
  block, whose Strike traits link the same way. Rules text's glossary links stay plain words, since they name bestiary glossary entries the pages don't
  link to. In screenshot builds a custom creature's page art is `StoreScreenshotArt`. An entry with Details gets an [Overview | Details] picker instead (`EntryTab`, opened on
  Details by `entry:<id>#details` links). `RootView` is the Mac's `battleCardFullScreenHost()`. The web
  fonts in `Generated` are registered at launch for the cards.
- `SourcebooksView` ("Sourcebooks"), from the sidebar's toolbar, is Turnkeeper's creature art settings adapted (a
  second copy; a third would move to Tabletop Kit), with the sourcebooks lore comes from above the PDFs of art.
- Sourcebook lore (`SourcebookLore`): `PageText` reads a page's lines with PDFKit (`selectionsByLine`, with sizes
  from the attributed string) and words by text range, whose bounds are exact where `characterBounds(at:)` can be a
  character off. The fonts' names come from the PDF's drawing commands (`LineFonts`, with the kit's `PageFonts`): PDFKit
  names only fonts installed on the device, and gives a bold label and the text after it in another font as one run.
  On a line with several fonts, each character is looked up by its box, and the runs are cut where the font changes.
  PDFKit's range for a line takes in the line break, which its text leaves out. The readers compare font families, not
  names, so italic belongs to the text around it; and a bold heading ends a creature's prose only in the stat blocks'
  family, since an adventure sets headings in its prose in another ("Campaign Role"). `DeityWriteups` finds deities' headings (1.4 times the body size,
  or 1.15 times in capitals, as Starfinder Player Core sets them), reads each page in column order and hands the
  section to `WriteupReader` (header: title, descriptor, stat lines, where the descriptor is all the prose above the
  first known stat line, up to 17 lines in Starfinder Player Core, with nothing else in between: Starfinder GM Core
  goes on with the next deity, whose stat lines would be taken; prose: `ParagraphReader`, up to the first
  subheading, a paragraph ending on a short line or starting indented) and `IntercessionReader` (boons and
  curses by their labels). `DeityTable` reads tables such as the Web Supplement's: a header of capitals read a
  word at a time (`TableHeader`), each column selected by its rectangle so neighbors can't run together, and
  each cell given to the name nearest its middle. `TextRepair` joins lines and repairs headings' case.
  `FieldGuideLoreSurvey` reads a whole library once, `LoreSourceChooser` picks each deity's sources, and the
  result ships as `sourcebooks.json`. On the device, `LoreStore` (an actor) reads the books the user adds or
  Scrollkeeper's folder holds (`SourcebookIdentifier`, `BookReader`) into `lore.json`, and `SourcebookModel` gives
  `PageView` the lore for its tabs (`PageTabs`). The store gives a page its lore as `SourcedLore`, with the titles
  of the books it is from, which its HTML ends with; it isn't stored or synced, since the records keep each book's
  lore under its title. The store gives way after each book, so a PDF added while others
  are read has its turn then. It tells which book it reads and how many wait (`LoreStore.Reading`): those not stored
  yet, or read by an older reader. A stored book whose PDF changed is found only at its turn, so it isn't counted.
  `SourcebookList` keeps its books by every name they go by, since each creature in the catalog asks for its book.
- Creature lore: `CreatureWriteups` reads pages in column order (`ColumnOrder` splits a wide column from a
  narrow sidebar where the fewest lines cross), finds stat block headings ("NAME CREATURE n", the level perhaps on
  the next line) and walks back to the heading naming the creature, else the nearest heading. Headings are told by
  their lines' heights, since some display fonts read back at the body's size: the commonest height of headings
  naming creatures is a creature's, and the nearest taller one (up to 1.4 times) above a creature's heading is its
  family's. Lore is stored by the match key of the printed name (`CreatureLore.keys(for:)` adds "Adult Horned
  Dragon" for "Horned Dragon (Adult)"), so `LoreStore` can choose among editions when shown
  (`SourcebookList.creatureBooks(for:)`). `FieldGuideLoreSurvey creatures` checks a book against Foundry's text;
  `lore-books` lists the books with Scrollkeeper's SKUs and maps adventure creatures to the bestiary creature
  whose text Foundry copied; `sample <folder> --art <community-use-artwork folder> --icons <Pathfinder-Icons.ttf>` writes each game's sample
  (`SampleSourcebook.all`: `pathfinder`, `starfinder`) into the folder as `<title>.pdf`. Each prints its bestiary's
  stat blocks (Monster Core's in `SampleStatBlocks`, Alien Core's in `SampleStatBlocks+AlienCore`) with that book's
  ORC attribution, and each creature's Paizo blog picture; it fails if a picture is missing. A stat line's further
  lines hang in from its label and the action icons are Paizo's Pathfinder-Icons font, so Pluck reads the stat
  blocks as it reads a Paizo book's: CoreGraphics embeds a subset of a font and has its glyphs read back as
  private code points, so `ActionIconEmbedder` replaces that with the font file, byte for byte, and gives each
  icon the text Paizo's PDFs give it ("[one-action]"). `SourcebookList.samples` routes each
  sample's lore only to entries whose IDs name its game (`Compendium.pf2e.…`, `Compendium.sf2e.…`).
- Ancestry and class lore: the import keeps a Details page's rules and puts `DetailsPage.loreMarker` where its lore
  was (`DetailsPage.loreRange`: from a class's "Roleplaying" heading, or the page's start, to "Mechanics" or
  "Initial Proficiencies"). `DetailsWriteups` finds the entry's title (chapter-sized, else section-sized; of several,
  the one whose section has most of the Details' own headings), reads its introduction and sections
  (`DetailsSectionReader.loreHeadings`, in title case or capitals; other headings in capitals are boxes of rules,
  left out) and stops where the rules begin: a heading naming heritages, class features or ancestry feats, a
  section-sized one naming the entry, or one as tall as its title. `DetailsParagraphs` keeps bullets and bold labels.
  `ColumnOrder` reads a row's lines (tops within 2 points, as a bullet and its text) left to right, and `PageText`
  drops pictures and control characters, which would otherwise split columns and paragraphs. `PageTabs` puts
  `SourcebookModel.detailsHTML(of:)` (the book's lore, or a note naming the book) in the marker's place.
  `FieldGuideLoreSurvey details` and `creatures` check the readers against Foundry's text, `TextQuality` flagging
  broken, hyphenated and run-together words, split paragraphs and stray characters.
- `ScrollkeeperLink` follows Scrollkeeper's app-handoff contract (`scrollkeeper://index` and `open`, the
  `scrollkeeperindex` list, `fieldguide://handoff` status links), as Pluck's bridge does; the Mac's Info.plist
  declares the types and scheme. Scrollkeeper for the iPad answers nothing: `download(sku:)` opens
  `scrollkeeper://download` in front (the kit's `PadLauncher`), and `takeArrivals(in:)` looks for the title in the
  shared list when the app is active again; `FieldGuideApp` then imports Scrollkeeper's folder. An awaited title is
  forgotten when the app ends, since the next launch reads new files in
  the watched folders, and a book anywhere else shows Process. The launcher isn't
  given Scrollkeeper's folder, which can outlive the app, so only a link that opens counts as installed.
  `step(for:)` gives each row's button or note (`SourcebookStep`). `readSharedLibrary(in:)` reads `library.json` in
  `ToolkitGroup.scrollkeeperFolder()` (tabletop-kit's `ScrollkeeperLibrary`): every title listed is owned, and
  downloaded when an up-to-date copy is on disk. Sourcebooks reads it when it opens, before asking for the index.
- `CatalogStore` (`@Observable`) holds the system, category, query and results, and keeps the system and
  category in user defaults. Prices are formatted in American English at import, whatever the Mac's locale.
- Search Everything: `GlobalSearch` (FieldGuideKit) holds every entry of the system, read once with
  `Catalog.summaries(in:)`, and ranks names in memory: names starting with the text, then names with each word
  at a word's start, then the rest. Text searches run on `TextSearcher`, an actor with its own connection, using
  `Catalog.rankedSearch` (bm25, the name weighted ten to one; the match materialized first so it runs once);
  a newer search cancels one still running. The sidebar shows `GlobalSearchResults` while its search has text,
  painted like a category's list (`skinScreen`, and each match an `entryRow`). On
  the Mac it is one list whose rows become `GlobalSearchRows`: macOS keeps the search field in the sidebar's list,
  so another list would replace the field being typed in and lose the focus;
  the entry column's toolbar button shows the sidebar with the search focused. From the entry alone (iPad
  portrait), iOS turns a request for every column into the list and the entry, so the button asks for the list
  and the entry first and every column a moment later. The columns get a compact width on the iPad too, so
  `RootView` decides whether the window shows one column at a time and passes it down as `showsOneColumn`. In a
  compact width (the iPhone), where the split view shows one column at a time, the list's toolbar has the button
  too, and it opens `SearchEverythingSheet` instead: `GlobalSearchResults` in a sheet, dismissed when a match or
  Show All is opened. The list hides its system switch there; the categories screen has it. `RootView` binds the
  split view's `preferredCompactColumn`: the categories at launch (the entry with `FIELD_GUIDE_SELECT`), the list or
  the entry when the search opens one. The categories are buttons there rather than the list's selection,
  because a selected category opens its list by itself in a collapsed split view, also when switching the
  system chooses one.
- `ColumnChoice` shows every column while no entry is chosen. An iPad held upright answers that at launch with the list
  and the entry alone, a moment after the views are on screen, so `keepingEveryColumnAtLaunch` waits for that answer
  and asks once more (#276). It waits at most fifteen seconds, or three in a window wider than tall, which may get no
  answer. `AppFirstLaunchUITests` must launch the app first after its install, or it can't see this.
- `FIELD_GUIDE_SELECT` opens an entry at launch and `FIELD_GUIDE_DATA` points the Mac build at another data
  folder, for trying pages out from a script.
- The Mac's store screenshots (`scripts/mac-store-screenshots.sh`) use a copy built with `STORE_SCREENSHOTS=1`:
  compiled with `-DSTORE_SCREENSHOTS`, signed ad hoc, under the bundle ID
  `io.github.scooper4711.FieldGuide.StoreScreenshots`, so its sandbox and settings are its own, and without the
  container migration. `FIELD_GUIDE_GROUP_CONTAINER` (a folder standing in for the App Group) and
  `FIELD_GUIDE_STORE_ART` (the art on a card's back) are read only in debug and screenshot builds.
- Mac menus: `FieldGuideCommands` adds the Go menu and Sourcebooks… to File. The store is the app's, so
  the system commands set it directly; Back and Search Everything reach the window through focused scene
  values (`goBack`, the navigator's Back, and `searchEverything`, `RootView`'s action), and
  `SidebarView` shows Sourcebooks for `isShowingSourcebooks`.
- Links and Back: a page's web view runs `LinkPeek`'s click script, which posts an in-app link and its rect;
  `PageView` shows the page in a `.popover` at that rect (`PeekView`, sized by the page's height from the height
  script; an iPhone shows it as a sheet, which the page fills). Open calls the `openEntry` environment action, `EntryNavigator.open`: `CatalogStore.reveal` picks the
  entry's category (and clears a search that hides it), the current entry goes into the history as a `Visit`
  (entry, the link it was opened at, its followed pages), and the selection moves. A selection made in the list
  is recorded the same way, through `selection`'s `didSet`. `goBack` pops the path, then the history; a switch
  of system forgets the history. macOS shows the stack's own Back on followed pages, so `EntryDetailView` adds
  a Back button to the entry's page only. An iPhone's entry page already has the system's Back, to the list, so
  there the app's shows only when a link's Open led to the entry (`isOpenedByLink`), with a curved arrow.
- The list shows an entry chosen elsewhere: `EntryListView` scrolls to its row, no farther than it takes, and again
  while rows are laid out, since a list only estimates the heights of rows that haven't shown. A row picked in the
  list is left where it is.
- `CategoryIcon` draws a category's SF symbol, or for Organized Play the Society emblem of the system: template PNGs
  in `Resources`, rendered 80 points high at 1x, 2x and 3x by `scripts/render-emblems.swift` from
  `scripts/emblems/*.svg` and scaled down to the text's size. They aren't an asset catalog: in the store build's tests
  on the hosted runner (Xcode 26.6), the Mac didn't find the emblems in a catalog of SVG image sets. The SVGs are the
  figure and star of a copy of Paizo's Pathfinder Society emblem (`Pathfinder Society Logo.svg`), and Stephen's
  simplified SVG rendering of the Starfinder Second Edition emblem (`starfinder-society-2e.svg`). About and the README
  name them Paizo's trademarks.
- About: Tabletop Kit's `AppNotices`, with `AboutInfo.fieldGuide` (`About.swift`): `AboutCommands` on the Mac and
  an `AboutSheet` from the sidebar's ⋯ menu on the iPad and iPhone.

### Painted skins (R10)
- `Skins/AppSkin.swift`: `AppSkins.style` (the kit's `SkinStyleSetting.app`: the `style` default, Painted when
  unset), `AppSkins.catalog` (the kit's tables with the `levels` group, and a Starship name plate in the app's
  `heading` slot) and `appSkin()`, which sets `\.skin` at `RootView` from the system shown. It sits outside the sheets, so they inherit it, and inside the battle cards'
  full-screen host, so a full-screen card doesn't. The kit's `SkinStylePicker` (in the ⋯ menu) and
  `SkinStyleCommands` (the Mac's View menu) show only when a skin's art is complete.
- `Skins/PaintedScreens.swift`: `skinScreen()` (the skin's background behind a list or page), `entryRow(_:)` (the
  kit's `skinListRow` with the banner look), `paintedPage(_:level:)` (panel, `EntryHeading`, `SkinLevel`) and
  `PageColors`, the panel's or popover's ink as CSS variables placed before the page's HTML, so they override
  `entry.css` in light and dark mode. `EntryWebView` loads again when only that stylesheet changes.
- **Text size**: `entry.css` multiplies its font sizes, except those in diagrams, by `--text-scale`. On iPhone and
  iPad, `PageTextSize` sets it from the system's text size, and at other sizes than the normal one also lets a long
  word break and a title go under its art. WebKit's own `-webkit-text-size-adjust` doesn't work on most iPads, whose
  web views load pages as a desktop browser does.
- `scripts/import.sh` runs the kit's `SkinArtImport --with levels` into `Generated/SkinArt`; CI's import cache key
  includes `Package.resolved`, since the kit's version decides the pieces.

## Updating and releasing
- `pf2e.release` holds a pf2e commit and the system release tags on it. `make import` fetches that one commit
  from `foundryvtt/pf2e` into `build/pf2e` (`scripts/fetch-pf2e.sh`) and runs `FieldGuideImport` on it.
  `scripts/update.sh` (`make update`) writes pf2e's newest `pf2e-*` or `sf2e-*` release
  (`scripts/latest-pf2e-release.sh`) to `pf2e.release`, imports and installs on the iPad.
- `IconMap` compares the Foundry icons whose files are on this machine and takes the matches saved in
  `icon-matches.tsv` (Foundry path, Rexard file, distance) for the rest; an import with the Rexard packs
  rewrites that table. `make import` also writes `import.sha256` (`scripts/fingerprint.sh`): a SHA-256 of the
  catalog's entries and traits and the battle cards' creatures; fonts and pictures are left out, since tool
  versions change their bytes.
- `scripts/build-app.sh` builds `build/Field Guide.app`: the `FieldGuide` executable, the SwiftPM resource bundles,
  an icon made from the iPad's, and `Generated/` (found through `Bundle.main`), signed by `scripts/sign-app.sh` (see
  Signing) with `Resources/FieldGuide.entitlements` (R7.5): the App Sandbox, network client (WebKit's web content
  process won't start without it, though pages are local), read-only access to files the user picks, and app-scoped
  bookmarks for the art library's PDFs and watched folders. `Resources/container-migration.plist` goes into the
  bundle's Resources; on the first sandboxed launch macOS moves `Application Support/Field Guide` and the
  preferences into the container. "Import from Scrollkeeper…" reads `ScrollkeeperDownloads.standard`: the `Files`
  folder in `ToolkitGroup.scrollkeeperFolder()` (tabletop-kit), which finds the group from the app's own
  entitlements on the Mac and is `group.io.github.scooper4711.tableside` on iOS (`ios/FieldGuide.entitlements`);
  then Scrollkeeper's pre-sandbox Mac folder, which only an unsandboxed build reaches; otherwise the folder
  picker. `scripts/make-dmg.sh` packages it (`make dmg`).
- `scripts/build-app.sh`, `scripts/archive-ipad.sh` and `scripts/install-ipad.sh` first run
  `scripts/check-generated.sh`, which refuses to go on when `Generated/` is missing or its fingerprint differs from
  the committed `import.sha256`, so a local build never bundles what an older importer made (such as lore a later
  import leaves out). CI imports fresh on every run.
- **Release workflow** (on `v*` tags, or called): fetches the `Artwork` submodule with the `ARTWORK_SSH_KEY`
  deploy key, installs `cwebp`, imports with `REXARD_PACKS=Artwork/rexard` and
  `COMMUNITY_USE=Artwork/community-use`, warns when `import.sha256` or `icon-matches.tsv` differs from the
  committed one, tests, builds the universal app and attaches `Field-Guide-<version>.dmg` to the release,
  creating a draft if there is none. Run by hand, it keeps the disk image as a workflow artifact instead.
- **Signing.** `scripts/sign-app.sh` signs the app with the first Developer ID Application certificate in the
  keychain, with the hardened runtime and a secure timestamp, or ad hoc when there is none (`SIGNING_IDENTITY`
  overrides it). On GitHub, `scripts/add-signing-certificate.sh` puts the certificate from the
  `DEVELOPER_ID_CERTIFICATE` and `DEVELOPER_ID_CERTIFICATE_PASSWORD` secrets into a temporary keychain; without it a
  release fails and a trial build is signed ad hoc. For a release, `scripts/notarize.sh` signs the disk image, has
  Apple's notary service check it (the `NOTARY_APPLE_ID`, `NOTARY_TEAM_ID` and `NOTARY_PASSWORD` secrets, or a
  notarytool keychain profile on a Mac) and staples the ticket to it. The team ID is kept only in the secrets and
  the keychain.
- **pf2e update workflow** (by hand only; a runner can't match icons new to `icon-matches.tsv`): when pf2e has a
  newer release, a Linux job lists the files
  changed between the two commits (fetched without their contents). If none is under `packs` or `static`, it
  commits `pf2e.release` alone. Otherwise a macOS job imports the new release; an unchanged fingerprint commits
  `pf2e.release` alone, and a changed one commits it with `import.sha256` and `icon-matches.tsv` and, if the
  app has a `v*` tag, tags the next patch version and calls the release workflow. Commits go through the
  GraphQL API (`scripts/commit-to-github.sh`) so GitHub signs them.

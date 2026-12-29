# Field Guide: architecture

Written from the code at commit `5545d12`. It shows the parts and how they fit. How each part works in detail is in the [design documents](docs/specs).

- [In short](#in-short)
- [Components](#components)
- [Dependency graph](#dependency-graph)
- [Subsystems](#subsystems)
- [How data moves](#how-data-moves)
- [Rules that hold it together](#rules-that-hold-it-together)
- [What is stored where](#what-is-stored-where)
- [Where it should go](#where-it-should-go)

Each diagram says what its arrows mean. "The kit" is [Tabletop Kit](https://github.com/scooper4711/tabletop-kit), the code the Tableside Toolkit apps share.

## In short

Field Guide is two programs that never run at the same time. A **build tool** reads the open rules data on a developer's Mac and writes one folder, `Generated`. The **app**, one SwiftUI code base for Mac, iPad and iPhone, carries that folder and shows it offline. What the rules data may not contain, the setting's lore and Paizo's art, the app reads on the user's device from the user's own PDFs. Art and custom creatures are in a library that Field Guide shares with Turnkeeper and Pawn Shop.

## Components

### Two programs, one folder

The app and the build tool meet only in `Generated`. Arrows: the way the data goes.

```mermaid
flowchart TB
    Sources["Open rules data"] --> Tool["Build tool"]
    Tool --> Generated["Generated folder"]
    Generated --> App["Field Guide app"]
    Generated -->|an archive| Android["Field Guide for Android"]
```

"Open rules data" is the pf2e system's repository and Paizo's Organized Play guides. The build tool also adds the icons, fonts and license texts. Field Guide for Android is an app of its own, which gets most of `Generated`, and the pages' stylesheet, as an archive (`scripts/make-android-bundle.sh`).

### What the app talks to

Everything outside the app is on the user's device or in the user's own iCloud. Arrows: the way the data goes.

```mermaid
flowchart TB
    PDFs["The user's PDFs"] --> App["Field Guide app"]
    App <--> Scrollkeeper["Scrollkeeper"]
    App <--> Library["Shared library"]
    App --> Lore["Lore in iCloud"]
    Library <--> Cloud["Art in iCloud"]
```

| Outside | What passes |
| --- | --- |
| The user's PDFs | Read for lore and for art. Never uploaded. |
| Scrollkeeper | Which books the user owns, and a request to download one. |
| Shared library | Art, custom creatures, and the art chosen for a creature. Turnkeeper and Pawn Shop use the same one, in the App Group's folder. |
| The user's iCloud | The shared library, through the kit. Lore is sent there too, but isn't kept yet ([#299](https://github.com/scooper4711/field-guide/issues/299)). |

Apart from iCloud, the app makes no network requests. A web link opens in the browser. What the apps agree on is written down once, in the kit's [COOPERATION.md](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md): [Scrollkeeper's shared folder](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#scrollkeepers-shared-folder), [Scrollkeeper's links](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#scrollkeepers-links), [the shared library](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#the-shared-library), [iCloud](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#icloud) and [the Android apps](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#the-android-apps).

## Dependency graph

From `swift package dump-package`: each target's dependencies, without the test targets. In all three diagrams an arrow means "depends on".

### The app's modules

Four modules stand under the user interface, and none of them knows it.

```mermaid
flowchart TB
    Entry["FieldGuide, iOS app"] --> UI["FieldGuideUI"]
    UI --> Kit["FieldGuideKit"]
    UI --> Skins["FieldGuideSkins"]
    UI --> Sync["LoreSync"]
    Sync --> Lore["SourcebookLore"]
    UI --> Lore
```

`FieldGuide` (the Mac app) and the iOS app are entry points of a few lines each. Everything they show is in `FieldGuideUI`.

### The importer's modules

The importer shares only `FieldGuideKit` with the app.

```mermaid
flowchart TB
    Import["FieldGuideImport"] --> Compendium["CompendiumImport"]
    Compendium --> Kit["FieldGuideKit"]
    Compendium --> LoreImport["LorespireImport"]
    Fetch["FieldGuideLorespire"] --> LoreImport
```

### The other tools

Two more tools use the app's modules without the user interface.

```mermaid
flowchart TB
    Survey["FieldGuideLoreSurvey"] --> Kit["FieldGuideKit"]
    Survey --> Lore["SourcebookLore"]
    Survey --> Samples["SourcebookLoreTestSupport"]
    Samples --> Lore
    Export["FieldGuideSkinsExport"] --> Skins["FieldGuideSkins"]
```

`FieldGuideLoreSurvey` finds out which book has which lore and writes the list the app ships. `FieldGuideSkinsExport` writes the painted looks as data, for Android.

### What comes from the kit

| Module | Kit products it depends on |
| --- | --- |
| `FieldGuideKit` | Bestiary |
| `FieldGuideSkins` | PaintedSkins |
| `SourcebookLore` | ArtExtraction, PageFonts, PDFKitSafety |
| `LoreSync` | none |
| `CompendiumImport` | Bestiary, CreatureImport, SourceAttribution |
| `FieldGuideImport` | CreatureImport |
| `SourcebookLoreTestSupport` | ArtExtractionTestSupport |
| `LorespireImport` | none |
| `FieldGuideUI`, for creatures and art | Bestiary, BattleCards, CreatureArt, CreatureIcons, ArtPieces |
| `FieldGuideUI`, for the shared library | SharedLibraries, TablesideSync, TablesideSyncUI, TablesideShared |
| `FieldGuideUI`, for its looks and About | PaintedSkins, AppNotices |

The remaining targets use the kit only through these.

## Subsystems

| Subsystem | Responsible for | Not responsible for | Owns | Called by | Runs |
| --- | --- | --- | --- | --- | --- |
| Import (`CompendiumImport`, `LorespireImport`) | Turning rules data into finished pages | Lore and creature art: it leaves them out | `Generated` | `scripts/import.sh` | In a tool of its own, one step after the other |
| Catalog (`FieldGuideKit`) | Reading, searching and filtering entries | Showing them, and anything of the user's | Nothing: it reads `catalog.sqlite` | `CatalogStore`, the importer | On the main actor; text search across everything on an actor with its own connection |
| Lore (`SourcebookLore`) | Reading books, and choosing which book's lore an entry gets | Art, and moving lore between devices | `lore.json` | `SourcebookModel`, `LoreSync`, the survey tool | On the actor `LoreStore`, one book at a time |
| Lore syncing (`LoreSync`) | Sending and merging whole books' lore | What is in it | Its sync state | `SourcebookModel` | On the actor `LoreSync` |
| User interface (`FieldGuideUI`) | Everything on the screen, the user's art, and the app's state | Reading PDFs itself | The settings | The two apps | On the main actor |
| Looks (`FieldGuideSkins`) | Field Guide's additions to the kit's painted looks | Drawing them | Nothing | `FieldGuideUI`, the export tool | Anywhere: constant data |

### Import

A document becomes a finished HTML page in the import, so the app has little rules knowledge to keep. Arrows: the way the data goes.

```mermaid
flowchart TB
    Scan["PackScanner"] --> Build["PageBuilder"]
    Enrich["Enricher"] --> Build
    Build --> Write["CatalogWriter"]
    Guides["LorespireLibrary"] --> Write
    Write --> File["catalog.sqlite"]
```

`CompendiumImporter` runs it all.

| Part | What it does |
| --- | --- |
| `PackScanner` | Reads the rules data's documents |
| `Enricher` | Turns Foundry's markup into links, checks and damage |
| `PageBuilder` | Writes an entry's page, with `CreatureBlock`, `HazardBlock` and `DetailLines` for each kind |
| `FacetExtractor` | Works out what an entry can be filtered by |
| `IconMap`, `ImageCollector` | Choose each entry's picture, and copy it |
| `LorespireLibrary` | Gives the Organized Play guides' entries |
| `CatalogWriter` | Writes the entries, the search index and the traits |

The creatures for the battle cards are written beside it by the kit's `CreatureImport`.

### Catalog

`Catalog` is the only code in the app that knows the database's tables. Arrows: calls or reads.

```mermaid
flowchart TB
    Store["CatalogStore"] --> Catalog["Catalog"]
    Store --> Query["EntryQuery"]
    Store --> Search["GlobalSearch, TextSearcher"]
    Search --> Catalog
    Catalog --> File["catalog.sqlite"]
```

`CatalogStore` is in `FieldGuideUI`, the rest in `FieldGuideKit`. A category's entries are read once, and `EntryQuery` filters and sorts them in memory. A search in the entries' text goes to the database.

`FieldGuideKit` also holds the small agreements between the import and the app: `EntryLink` (how a link names an entry), `ItemArtPath` (how a page asks for an item's art), `PageDescription` and `DetailsPage` (where lore goes in a page).

### Lore

One actor, `LoreStore`, stands between the books and everybody who wants lore. Arrows: calls or reads.

```mermaid
flowchart TB
    Store["LoreStore"] --> List["SourcebookList"]
    Store --> Reader["BookReader"]
    Reader --> Writeups["Write-up readers"]
    Writeups --> Lines["PageText, TextRepair"]
    Store --> File["lore.json"]
```

| Part | What it does |
| --- | --- |
| `SourcebookList` | The shipped list, `sourcebooks.json`: the known books, and which one supplies which deity |
| `BookReader` | Reads one PDF into a `BookLore`, with its reader version |
| Write-up readers | `DeityWriteups`, `DeityTable`, `CreatureWriteups`, `DetailsWriteups`: find an entry's text by the page's layout |
| `PageText`, `TextRepair` | Lines with their fonts and sizes, put together as sentences again |

Lore is kept by book, not by entry. Which book an entry's lore comes from is chosen when it is shown, so the order of reading doesn't matter.

`PlaceReader` and its helpers read places from a world book. The app doesn't use them yet: they are for the planned World category ([#215](https://github.com/scooper4711/field-guide/issues/215)).

### Lore syncing

`LoreSync` moves books' lore between a `LoreStore` and the user's private iCloud database. Arrows: calls.

```mermaid
flowchart TB
    Sync["LoreSync"] --> Store["LoreStore"]
    Sync --> Coder["LoreRecordCoder"]
    Sync --> State["LoreSyncState"]
    Sync --> Engine["Apple's CKSyncEngine"]
```

It is Field Guide's own engine, older than the kit's, and doesn't carry lore to another device yet ([#299](https://github.com/scooper4711/field-guide/issues/299)). The shared library syncs apart from it, through the kit's `TablesideSync`.

### User interface

`FieldGuideUI` holds four groups that could each be a subsystem. The painted looks (`AppSkins`, `PaintedScreens`) are used by most screens and are left out here; so is the app creating the models at launch. Arrows: uses.

```mermaid
flowchart TB
    App["App and window"] --> Lists["Lists and filters"]
    App --> Pages["Pages"]
    Lists --> Books["Sourcebooks screen"]
    Lists --> Models["Models"]
    Pages --> Models
    Books --> Models
```

| Group | Main types | Responsible for |
| --- | --- | --- |
| App and window | `FieldGuideApp`, `RootView`, `EntryNavigator`, `FieldGuideCommands` | Launch, columns, Back, menus, files and links from outside |
| Lists and filters | `SidebarView`, `EntryListView`, `FilterView`, `GlobalSearchResults` | Finding an entry |
| Pages | `PageView`, `EntryWebView`, `PeekView`, `CreaturePageBar` | Showing an entry, its links and its battle card |
| Sourcebooks screen | `SourcebooksView`, `SourcebookRowView` | Adding books and PDFs, and what was read |
| Models | `CatalogStore`, `SourcebookModel`, `ArtModel`, `ScrollkeeperLink` | The state the screens show |

#### Pages

An entry's page is HTML in a web view, and everything it needs comes from the app. Arrows: uses.

```mermaid
flowchart TB
    Page["PageView"] --> Tabs["PageTabs"]
    Page --> Creature["CreaturePageHTML"]
    Page --> Web["EntryWebView"]
    Page --> Peek["PeekView"]
    Peek --> Web
    Web --> Handler["ResourceSchemeHandler"]
```

| Part | What it does |
| --- | --- |
| `PageTabs` | Which tabs an entry has, and the lore put into its page |
| `CreaturePageHTML` | Writes a custom creature's page, which the catalog can't have |
| `EntryWebView` | Loads the page with `entry.css`, and hands every tapped link back |
| `ResourceSchemeHandler` | Answers the page's requests for pictures, fonts and the stylesheet |
| `PeekView` | A linked page in a popover |

#### The user's art

`ArtModel` is the one place that knows where a creature's or an item's picture comes from. Arrows: calls.

```mermaid
flowchart TB
    Art["ArtModel"] --> Opening["SharedLibraryOpening"]
    Art --> Contents["CreatureLibraryContents"]
    Art --> Store["CreatureArtStore (kit)"]
    Art --> Cloud["LibrarySync (kit)"]
    Opening --> Library["SharedLibrary (kit)"]
    Contents --> Library
```

It takes the art chosen in Turnkeeper or Pawn Shop first, then art matched by name. It also follows changes the other apps make, and closes the shared library when the app goes to the background.

#### The user's books

`SourcebookModel` shows what `LoreStore` holds, and `ScrollkeeperLink` knows which books the user owns. Arrows: calls.

```mermaid
flowchart TB
    Screen["SourcebooksView"] --> Model["SourcebookModel"]
    Screen --> Link["ScrollkeeperLink"]
    Screen --> Downloads["ScrollkeeperDownloads"]
    Model --> Store["LoreStore"]
    Model --> Sync["LoreSync"]
```

## How data moves

### From rules data to the app

This runs on a developer's Mac, never on the user's device (`scripts/import.sh`).

```mermaid
sequenceDiagram
    participant S as import.sh
    participant L as FieldGuideLorespire
    participant I as FieldGuideImport
    participant G as Generated
    S->>L: download the guides
    S->>I: run the import
    I->>G: creatures
    I->>G: catalog, images, fonts
    S->>G: art for cards and looks
    S->>S: store the fingerprint
```

The fingerprint (`import.sha256`) is committed, `Generated` is not. A build stops when the two don't match.

### From a book to an entry's lore

A book is read once, and its lore stays when the PDF goes away.

```mermaid
sequenceDiagram
    participant M as SourcebookModel
    participant S as LoreStore
    participant R as BookReader
    participant P as PageView
    M->>S: read these PDFs
    S->>S: known and already read?
    S->>R: read the book
    R-->>S: BookLore
    S->>S: save lore.json
    M->>S: what does each entry get?
    P->>M: lore of this entry
```

A book is read again when its PDF changed, or when a newer reader version comes with an update.

### From a tap to a page

The page's text comes at once, and its art follows.

```mermaid
sequenceDiagram
    participant P as PageView
    participant C as CatalogStore
    participant W as EntryWebView
    participant A as ArtModel
    P->>C: page of this entry
    C-->>P: HTML
    P->>W: HTML, lore put in
    W->>A: picture of this creature
    A-->>W: picture, or none
    W->>P: a link was tapped
```

`ResourceSchemeHandler` stands between the web view and `ArtModel`. A tapped link opens a popover first, and Open there makes it the chosen entry.

## Rules that hold it together

- `FieldGuideKit`, `SourcebookLore`, `LoreSync` and both import modules never import SwiftUI or `FieldGuideUI`.
- The app never imports `CompendiumImport`. What both must agree on is in `FieldGuideKit`.
- `SourcebookLore` doesn't know the catalog. The app tells it which entries exist (`LoreSubjects`).
- Only `LoreStore` writes lore, and only `Catalog` and the importer know the database's tables.
- The import leaves out the setting's lore and creature art, always ([docs/lore.md](docs/lore.md)).
- A change to the catalog's tables raises `CatalogWriter.schemaVersion`, since Field Guide for Android checks it.
- A change to how a book is read raises `BookReader.version`, so books are read again.

## What is stored where

A refactoring must not break any of these.

| What | Where | Owner | Who else reads it |
| --- | --- | --- | --- |
| Entries, traits, search index | `catalog.sqlite` in `Generated`, inside the app | Import | Field Guide for Android |
| Icons, fonts, licenses, art of the painted looks | Folders in `Generated` | Import | Field Guide for Android |
| The pages' stylesheet | `entry.css`, in `FieldGuideUI`'s resources, written by hand | User interface | Field Guide for Android; the pages of the import and of `SourcebookLore` rely on its classes |
| Stat blocks and art of the battle cards | `Creatures` and `CardArt` in `Generated` | Import, with the kit | Nobody |
| Lore by book, and the folders watched for it | `lore.json` in the app's own storage | Lore | Older and newer versions of the app |
| Lore on its way to other devices | iCloud, record type `BookLore`, zone `Lore`, Field Guide's own container. Not kept yet ([#299](https://github.com/scooper4711/field-guide/issues/299)) | Lore syncing | Field Guide on other devices |
| What was synced | `lore-sync-state.plist`, beside `lore.json` | Lore syncing | Older and newer versions of the app |
| Art, custom creatures, chosen art, and the folders watched for art | The shared library, in the App Group's folder. It has its own iCloud container. | The kit's `SharedLibraries` and `TablesideSync` | Turnkeeper, Pawn Shop |
| Scrollkeeper's list and downloads | Scrollkeeper's folder in the App Group | Scrollkeeper | Field Guide only reads them |
| Game system, category, look, Stats or Lore, the Sourcebooks filter | The device's settings (user defaults) | User interface | Nobody |

Field Guide for Android also relies on the words of the links inside pages (`entry:` and `trait:`), the keys of categories and filters, and the format of `skins.json`.

There is nothing in the Keychain. Lore and art can be read again from the PDFs. **Custom creatures can't be made again:** Field Guide shows them and never changes them, since they are Turnkeeper's.

## Where it should go

This part is a proposal, without a date or a promise.

The modules' borders are sound: no module knows one above it, and the importer and the app are well apart. What has grown without a plan is inside two modules. `FieldGuideUI` has 47 files, and nothing stops any of them from using any other. `SourcebookLore` has 32, for two different jobs.

### What is untidy today

| What | Why it matters |
| --- | --- |
| Models and screens are in one module | `CreatureLibraryContents`, a model, takes a constant from `Thumbnail`, a view. The compiler can't object. |
| Lore and art each read the user's PDFs on their own | Six places in the app start both, one after the other or side by side: launch, books that arrive, an opened PDF, Check Again and the two import buttons. Each keeps its own list of watched folders, and Stop Watching ends only the art's. |
| `SourcebookLore` reads PDFs and also stores lore | Syncing and showing lore need no PDF code, but get it. The World category will add more readers. |
| `DataLocation` is in `CatalogStore.swift` | The art, the looks and the pages all need it, so all depend on the catalog's file. |
| `creature/`, the path of a creature's picture, is written out in four files | `ItemArtPath` does the same for items in one. |
| A stat block's page is written twice | `CreatureBlock` in the import and `CreaturePageHTML` in the app must look the same, and only `entry.css` and care keep them so. |
| `LoreSync` is a second sync engine | The kit has one now, with the cases this one lacks. |

### Step 1: a module for the models

`FieldGuideLibrary` would hold the state, without SwiftUI. Arrows: depends on.

```mermaid
flowchart TB
    UI["FieldGuideUI"] --> Library["FieldGuideLibrary (new)"]
    Library --> Kit["FieldGuideKit"]
    Library --> Lore["SourcebookLore"]
    Library --> Sync["LoreSync"]
```

`CatalogStore`, `SourcebookModel`, `ArtModel`, `ScrollkeeperLink` and their helpers move there. They import no SwiftUI today, so this is mostly moving files. `DataLocation` gets a file of its own, and the picture path goes to `FieldGuideKit`, beside `ItemArtPath`.

### Step 2: one way in for the user's PDFs

One type would take every PDF and folder, and give it to both readers. Arrows: the way a PDF goes.

```mermaid
flowchart TB
    Launch["Launch"] --> Intake["PDF intake (new)"]
    Buttons["Sourcebooks buttons"] --> Intake
    Opened["Opened PDF"] --> Intake
    Intake --> Lore["LoreStore"]
    Intake --> Art["CreatureArtStore (kit)"]
```

It would own the one list of watched folders, so Stop Watching means both.

### Step 3: readers apart from the store

`SourcebookLore` would keep what lore is and where it is stored, and the PDF readers would move out. Arrows: depends on.

```mermaid
flowchart TB
    Reading["BookReading (new)"] --> Lore["SourcebookLore"]
    Sync["LoreSync"] --> Lore
    Library["FieldGuideLibrary"] --> Reading
    Library --> Sync
```

`LoreStore` calls `BookReader` itself today. It would get the reader from outside, as `LoreSync` already gets its queue. This is best done before the World category adds a second kind of reading.

### Step 4: the kit's sync engine

`LoreSync` would keep only what a lore record looks like and what to do when two disagree. Sending, retrying and pausing would be the kit's ([#267](https://github.com/scooper4711/field-guide/issues/267)).

### Later, if it still hurts

- **A module for the pages.** `EntryWebView` and its helpers are a clear group. They use the looks and the models, so they can only move after step 1.
- **The importer's own copies of the kit's code** ([#41](https://github.com/scooper4711/field-guide/issues/41)). With them, one description of a stat block could serve both pages.

### What should stay

- **One user interface module for all three devices.** The differences between them are small and sit beside each other.
- **Finished HTML in the catalog.** It keeps the app simple and lets Android show the same pages.
- **`CompendiumImport` as one module.** It is large, but it has one job, one user and one way in.

# World lore: design

Draft from #216. It follows sourcebook lore's design: the catalog ships the skeleton, and the user's PDF fills it in on the device.

## The place list (`world-places.json`, `WorldPlaces`)
A file written by hand from the book's bookmarks, in `SourcebookLore/Resources` beside `place-styles.json`: for each book, its regions in order, each with the names of its places in order. Names only. A place's id is `world.` and its name as a slug (`Place.id`); the region isn't part of it, since the id keys stored and synced lore and another book may nest the place differently. The World Guide has 10 regions and 62 places.

**No catalog rows.** The importer doesn't know places. The app makes the entries from the places it keeps, with name, region and order from the list, and hands them to `CatalogStore.addedEntries`, which the category list, a category's entries, both searches by name, the page and `reveal` ask already. No place kept means no World category (R1.3), and a feature that forgets the places lacks them, where a catalog row that a query forgets to hide would show one without text. The catalog, its fingerprint and Field Guide for Android don't change. What a bookmark or link to a place shows where it isn't imported is decided with the page (#224).

## Reading a book (`PlaceLore`, `PlaceReader`, `PlaceStore`)
Places don't live in `BookLore`: a released build decodes only the keys it knows, so it would drop `places`, save the record at the newer reader version, and upload the stripped copy on its next full upload (Maud's review). Instead:

- `BookPlaces` holds a book's places with `BookLore`'s provenance fields; both are a `BookRecord`, which has the merge rule. It syncs as a record type of its own, `PlaceLore`, in the Lore zone (`docs/specs/lore-sync/design.md`). An older build can't decode it, drops it on receipt, and never uploads it.
- A local `places.json` beside `lore.json`, with its own `PlaceReader.version`. `BookLore` and `BookReader.version` stay as they are, so no bestiary is read again. A book that supplies only places has no `BookLore`.
- The World Guide's places take 376,602 bytes as JSON, the same on iOS and the Mac: every device can load them.

`PlaceReader` matches each place to its bookmark by title, never by position. A place whose bookmark isn't found, or whose title isn't on the bookmark's page, stays a stub; it never takes a neighbor's text (an errata edition can move bookmarks).

**Where a place ends.** Bookmarks point to pages, and places start in the middle of one (The Lake of Mists and Veils and Mendev share a page). So a nation's text runs from its title's line to the title of the next bookmark, whatever that names; if that title isn't on its page, to the end of the page before it, so text can be missed but never mixed. A region's introduction runs from its bookmark to its first place's title.

**Two columns.** A page has a wide column of prose and a narrow margin column of sidebars, which change sides from page to page. The prose column is around the page's widest line of text; what lies beside it is margin, without the outer tenth of the page, where chapter tabs and page numbers are. A page without a line of text over 40% of its width (a region's opening map and panel) is skipped.

**Sidebars belong to the region.** Of the World Guide's ten Notable Figures, each introduces "public figures in the region", and Timeline, Economics and Relations are regional too. Sidebars on one subject don't sit beside the place they are about ("Legal Rahadoumi Faiths" is printed beside Qadira). So all of them go to the region, with their page, from its bookmark to its last place's end. One that runs over the page (a timeline) continues. In a sidebar, a smaller heading (a figure's name) opens a part, one with no text under it (a picture's caption) is dropped, and a year opens a labeled paragraph.

**Rules stay out.** In the prose column, the text from a stat block's heading to the next heading isn't read. A sidebar with a stat block presents that item or feat, under a sentence of introduction, so it is left out whole.

**Sizes, not fonts.** A line's kind comes from its size and column, and from its capitals: a line all in capitals at the text's size is a picture's caption. `LineFonts` gives the fonts' true names on every device (#230), but a page whose drawing commands can't be matched keeps PDFKit's stand-ins, and it should still read. One font is named, that of the stat blocks' headings, which are as large as the prose's; they are also told by their text ("ITEM 1"), for such a page. A heading in small capitals is told by its first letter's size, since most of its letters are as small as the text.

The sizes and that font are kept per book in `place-styles.json`, by the book's title, so a second book brings its own. It is written by hand, so it stands apart from `sourcebooks.json`, which the survey tool writes anew: a run would drop the styles, and every place would silently stay a stub. The World Guide joins `sourcebooks.json`'s `books`, and so the Sourcebooks screen, when its places can be kept and shown.

**What is kept** (`PlaceLore`): the page, the sections (`DetailsSection` with its `Paragraph`s, reused), and the sidebars, each a heading, its page and its own sections (Notable Figures: one without a heading, then one per figure).

The region panels sit on each region's opening page, one panel for all its nations. Reading which label belongs to which nation needs the page's layout. The first version tries it on one opener; if it isn't reliable, the summary stays out and becomes its own ticket. A hand-made table instead would ship the book's facts to users without the book: that needs Stephen's word first.

## Links (`PlaceLinker`)
At render time, not when reading, so a catalog update brings new links without reading the book again. The matcher is built once per catalog, off the main thread. The links' own ticket (#226) says what makes a creature "named". It matches whole words against the names of deities and named creatures in the catalog, case-sensitively, longest name first, skipping `world-link-exceptions.json` (short names that are also ordinary words). Only the first mention per section links, so a page doesn't turn blue.

## The page (`WorldPage`)
One long page, without tabs (Stephen's choice, 2026-12-24): the name with the region under it as a link, the sections, and a last line naming the book and page. A region's page adds a list of links to its places that have a page, then its sidebars as `<aside>` (the style Organized Play's cards use), each with its own page number and Notable Figures with a smaller heading per figure. The region panel's summary (capital, government and so on) isn't read yet.

`WorldPlaces.pages(from:)` makes the pages from the kept places, in the books' order. A real book's text wins over the sample's, place by place. A place without text, or one that only a later version of the app has a name for, gets none.

## The category (`WorldEntries`)
The places aren't in the catalog. They become entries of the category `world` in `CatalogStore.addedEntries`, beside the user's custom creatures, so the list, the search, the links and Back work as for any entry, and the category exists exactly while there are places. Its list keeps the book's order; a region is the first row of its own section. The pages are in `CatalogStore.addedPages`, so nothing changes in the catalog or for Field Guide for Android.

Only the chosen category is kept between launches, and the places come from the store a moment after the start, so an app closed on World opens on the first category. A link to a place that isn't there does nothing.

## The sample sourcebook
Pathfinder's sample has two regions with three places of placeholder text, found by its PDF's bookmarks as in the real book. Its names and type sizes are in `world-places.json` and `place-styles.json` under the sample's title.

## Sync and size
Places sync as their own record type (above), their text as an asset, so the 1 MB record limit doesn't apply and `BookLore` doesn't grow. The record type has to be in CloudKit's Production before a build that writes it.

## Not now
Searching a place's text (lore text isn't searched for any kind today; search is the catalog's FTS table, built at import); maps and pictures; Starfinder's Pact Worlds; settlements as their own entries (the bookmarks stop at nations); Android.

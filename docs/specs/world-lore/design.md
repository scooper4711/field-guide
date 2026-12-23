# World lore: design

Draft from #216. It follows sourcebook lore's design: the catalog ships the skeleton, and the user's PDF fills it in on the device.

## The place list (`world-places.json`, `CompendiumImport.WorldPlaces`)
A hand-made file in `SourcebookLore/Resources`, beside `sourcebooks.json`: for each place, an id (`world.<place>`, slugged; the region is a field, not part of the id, since the id keys stored and synced lore and another book may nest the place differently), its name, its region, its kind (region or nation), its order, and the book and bookmark that describe it. The World Guide's 10 regions and 62 places come from its bookmarks, which name them all. A script run by hand against the user's PDF prints the outline for checking. Nothing is read from the PDF at import time: CI has no copy.

`FieldGuideImport` adds a row per place: category `world` (Pathfinder only), facet `.section` = the region, sort key the zero-padded order, no text of its own beyond a stub that names the book. `sectionOrder` is `.catalog`, as for Organized Play. Unlike Organized Play's rows, these stay in `scripts/fingerprint.sh`'s fingerprint, since the file is committed. Android: Lena chooses between the bundle step removing `world` rows together with their `search` rows, and her reader skipping a category it doesn't know. She hears before the first row exists.

## Reading a book (`PlaceLore`, `PlaceReader`, `PlaceStore`)
Places don't live in `BookLore`: a released build decodes only the keys it knows, so it would drop `places`, save the record at the newer reader version, and upload the stripped copy on its next full upload (Maud's review). Instead:

- A record type `PlaceLore` per book in the Lore zone, its text as an asset, with `BookLore`'s provenance fields and merge rule. An older build can't decode it, drops it on receipt, and never uploads it. The new record type must be deployed to CloudKit's Production before the first TestFlight build that writes it (Stephen's step).
- A local `places.json` beside `lore.json`, with its own `PlaceReader.version`. `BookLore` and `BookReader.version` stay as they are: the World Guide isn't in `sourcebooks.json` today, so it is read the first time it is seen, and no bestiary is read again.
- Measure the World Guide's `places.json` before settling: every device loads it.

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
A place's page is the stub until a book gives it lore. With lore: the summary as a definition list, then the sections, and a footer naming the book and page. A region's page adds a list of links to its places, then its sidebars as `<aside>` (the style Organized Play's cards use), Notable Figures with an `h3` per figure.

## Sync and size
Place lore syncs as its own record type (above), its text as an asset, so the 1 MB record limit doesn't apply and `BookLore` doesn't grow.

## Not now
Searching a place's text (lore text isn't searched for any kind today; search is the catalog's FTS table, built at import); maps and pictures; Starfinder's Pact Worlds; settlements as their own entries (the bookmarks stop at nations); Android.

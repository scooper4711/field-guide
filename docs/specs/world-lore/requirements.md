# World lore: requirements

Draft from #216, for the epic #215. Field Guide gains a category of places in the Pathfinder setting (the Inner Sea's regions and nations), whose text comes from the user's own Lost Omens books, read on the device as sourcebook lore is (R9 of `docs/specs/field-guide/requirements.md`). Lost Omens: World Guide comes first; other books follow.

## R1 The category
- R1.1 One sidebar category, "World", under Pathfinder only. Starfinder has none.
- R1.2 Its list is grouped by region, the regions in the book's order (Absalom and Starstone Isle … Shining Kingdoms), each region's places under it in the book's order.
- R1.3 A place exists in the app only once a book on the user's devices, or a sample sourcebook, has given it text (Stephen, 2026-12-24: "The entries don't exist until imported. The world category doesn't exist if no places have been imported."). Without any place, there is no World category, and nothing says so in its place.
- R1.4 Search finds places by name. Searching their text is a later ticket.
- R1.5 Field Guide for Android doesn't show the category (it doesn't read PDFs).

## R2 A place's page
- R2.1 A nation's page shows its sections in the book's order. Its summary (capital, government, ruler, languages and the other labels of its region's panel) comes above them once the reader reads the panel, which it doesn't yet.
- R2.2 The book's sidebars (Timeline, Notable Figures, Economics, Relations and the ones on a single subject) are about the region, and the World Guide prints them beside whichever nation's text falls on the page. They show on the region's page, not a nation's.
- R2.3 A region's page shows the region's own introduction, lists its places as links, then shows its sidebars, each figure's name in Notable Figures as a heading.
- R2.4 No maps or pictures from the book in the first version.
- R2.5 The page says which book and page its text comes from; a sidebar says its own page.
- R2.6 Rules the book prints among the prose (items, feats, backgrounds, archetypes) are left out: the catalog has them.

## R3 Links
- R3.1 Names of deities and named creatures in a place's text link to their entries, as other Field Guide links do.
- R3.2 A name links only when it is a whole name, matched case-sensitively, and not on the list of exceptions (names that are also ordinary words).
- R3.3 Archetypes, ancestries and backgrounds link only where a hand check shows no false matches.
- R3.4 Places link to each other where the text names another place in the list.

## R4 Where the text comes from
- R4.1 The list of places (names, regions, order) is committed with the app, written by hand from the book's outline: names and short labels only.
- R4.2 The text is read from the user's PDF on the device, never bundled, never in the repo, never in tests: tests use synthetic pages.
- R4.3 A place's lore is kept and synced apart from the book's other lore, with the same provenance (R9.6), so a build that doesn't know places can't lose them; it is read again when the place reader changes.
- R4.4 The sample sourcebook gains placeholder text for a few places, so the category can be shown without a real book.

## R5 Other books
- R5.1 A later book adds places to the list and lore to existing places. When two books describe a place, the page shows both, newest book first, each under its own heading.
- R5.2 Cheliax, Infernal Inheritance follows the World Guide, with its own hand-made outline (its PDF has no usable bookmarks).

# Field Guide: requirements

An iPad, iPhone and Mac app for looking up Pathfinder 2e and Starfinder 2e rules at the table, in the manner of
Foundry VTT's compendium browser.

## R1 Data
- R1.1 The content comes from the Foundry pf2e system repository (whose `packs` folder holds both
  systems), at the release named in `pf2e.release`, which the import downloads from `foundryvtt/pf2e`.
  `PF2E_REPO` reads another checkout instead, for development.
- R1.2 `make update` switches `pf2e.release` to pf2e's newest release, imports again and installs the app on
  the iPad, so new and corrected content arrives with one command. Run by hand, a GitHub workflow makes the same
  switch and,
  when the new release changes the imported compendium and the app has a release, tags the next patch version
  and builds it into a draft release to publish; a pf2e release that changes nothing Field Guide shows makes
  no release.
- R1.3 The import is repeatable: running it twice on the same pf2e release gives the same result, on this
  Mac or on GitHub. It needs the network only to download a pf2e release it doesn't have.
- R1.4 Each import writes a report: entries per system and category, links that lead nowhere, and
  enrichers it could not convert.

## R2 Systems
- R2.1 One app holds both systems. A Pathfinder / Starfinder switch at the top changes everything shown,
  and the app remembers the choice. It shows once: over the categories, or, with the sidebar hidden, in the list's
  toolbar. An iPhone has it on the categories screen only.
- R2.2 Each system shows only its own packs.

## R3 Categories
- R3.1 Foundry's compendium browser tabs: Actions, Bestiary, Campaign Features, Equipment, Feats, Hazards
  and Spells.
- R3.2 Also: Conditions, Ancestries, Heritages, Backgrounds, Classes and Deities; and from the rules journals,
  Archetypes and Domains, each page an entry. The Remaster Changes journal is not imported, and links to its
  pages read as plain text.
- R3.3 A category with no entries in a system, such as Campaign Features in Starfinder, is not shown.
- R3.4 GM Screen, first in the list: each page of the system's GM Screen journal (such as DCs by Level,
  Simple DCs and Encounter Budget) is an entry, filterable by its section (Playing the Game, Running the
  Game, Subsystems and Variant Rules). Section headings with no content of their own are left out, and links
  between pages work.
  The Detecting Creatures page shows a state diagram of the senses states (with its notes), and the Counteracting
  page a flowchart of the counteract check, both styled for light and dark.
- R3.5 GM Screen also has an Areas entry per system: grid diagrams the import draws from the rules for measuring
  areas (every second diagonal counts as 10 feet, except that 10-foot reach reaches 2 squares diagonally), one each
  for bursts, emanation and reach from a Medium creature, emanation and reach from a Large creature, emanation from
  a Huge creature, orthogonal and diagonal cones, and lines at five slopes (straight; 3 across, 1 down; 2 across, 1
  down; 3 across, 2 down; diagonal), each labeled at its start and starting as soon as it keeps a clear square from
  the lines above. Each diagram nests its common sizes on one grid, each size in its own color from a
  color-blind-safe palette (Okabe-Ito: blue, orange, green, yellow, sky blue, from the smallest outward) and
  outlined in a stronger tone of that color, with a key. The diagrams are inline SVG that follows light and dark
  mode, and use no Paizo art.
- R3.6 Guides: the pages of the Ancestries and Classes journals that no ancestry or class is named for are
  listed with what they concern: Index and Standardized Ancestry Feats at the top of Ancestries, Versatile
  Heritages at the top of Heritages, and Draconic Sorcerer Bloodlines and Draconic Connections after the Sorcerer
  in Classes. There is no Journals section: the Hero Point Deck is left out, and a journal no rule places is
  reported by the import instead of shown. Links to skill-action macros open the action they run.

- R3.7 Each category has a symbol in the sidebar. Organized Play's is the Society emblem of the system shown: the
  Pathfinder Society emblem's figure and star, without its ring, and the Starfinder Society emblem, in the row's
  color, credited to Paizo with the other notices.

## R4 Browsing
- R4.1 Each category lists its entries with a small image, name, level (where it has one) and type.
- R4.2 Search matches names as you type, ignoring case and accents. A switch extends the search to the
  entries' text.
- R4.3 Filters: level range, rarity, traits and source in every category that has them, plus each
  category's own: action type; creature size; equipment type; feat category; hazard complexity; spell
  rank, kind (cantrip, focus, ritual), tradition and casting time; a deity's sanctification, divine
  attribute, divine skill and favored weapon. Sanctification is Holy, Unholy or None, and a deity that can be either
  is found under both; whether it can or must be is on its page.
  The filters open in a popover sized to what they hold (on an iPhone, a sheet). A facet with up to 5 values
  shows them as pills with their counts, one with 6 to 16 as a menu, and one with more as a field: typing part
  of a value suggests the values containing it, and chosen values show as chips with an ✕. The fields come last.
  While typing, the filters scroll to keep the suggestions above the keyboard, and the field too where both fit.
  The level range reads as two menus, lowest and highest ("5 – 8"); each grays out the levels that would put the
  lower above the higher, so both may be the same level but the range can't be reversed. Switching between Pathfinder and
  Starfinder clears the filters, whose values belong to the other system, and keeps the search text. For
  traits, tradition and divine attribute the user chooses whether an entry must have all the chosen values or any of
  them: all for traits, any for the other two at first. Every other facet matches any chosen value, also where an entry
  has two, such as a deity's sanctification or favored weapons.
- R4.4 Sort by name or by level.
- R4.5 The number of matching entries is shown.
- R4.6 Search Everything, in the sidebar and from a button beside the entry, searches every category of the
  system as you type, the search keeping the keyboard: names as in R4.2, or with a switch the entries' text, names counting most. Matches are
  grouped by category, the category with the best match first, showing the first ten and how many there are;
  a match opens its entry, and Show All opens the category's list searched the same way.

## R5 Entries
- R5.1 An entry shows its image, name, type and level, traits (rarity colored as in Foundry), the details
  of its kind (such as a spell's range, area, targets, defense and duration, or an item's price and bulk),
  and its description.
- R5.2 Foundry's text enrichers become readable text: checks ("DC 20 basic Reflex save"), damage, areas,
  inline rolls and localized text. Damage formulas are worked out from the entry's rank or level (a rank 2
  spell's `floor(@item.level/2)d6` reads "1d6") and a creature's level; ones that depend on the reader's
  character are described as the books do ("1d6 per level", "1d6, increasing by 1d6 at 3rd level and every 2
  levels after", "your Strength modifier"), counting from the entry's own level (Tabletop Kit's
  `FormulaWording`).
- R5.3 Links to other compendium entries and traits open their page in a popover beside the link, sized to the
  page up to 460 by 560 points; on an iPhone, in a sheet as wide as the screen. Its Open shows a listed entry as if chosen in the sidebar (its category, the row
  selected and fully visible, scrolled to if need be), at the tab or heading the link names; a trait's page is pushed onto the entry's.
  Back works like a browser's: it steps back through the pages followed, then to each entry left, however it
  was left (Open, the list, Search Everything), as it was. An iPhone's page has the system's Back, to the list, and shows this
  one, a curved arrow, only for an entry a link's Open led to. Links to entries the app doesn't hold read as plain
  text.
- R5.4 Creatures and hazards show their stat block like any other page, their lore (R8) and their battle card a
  button away. The stat block is a full one: traits, Perception and senses, languages, skills, attribute modifiers, items, AC, saves, HP,
  immunities, resistances and weaknesses, speeds, Strikes, actions and reactions in stat-block order, and
  spellcasting by rank; then the creature's description.
- R5.5 Tapping a trait shows its description. A trait that has one is underlined as the links in the text are.
- R5.6 An ancestry or class switches between its overview and its Details, its page in the Ancestries or
  Classes journal, when it has one; a link to that journal page opens the entry on its Details.

## R6 Images
- R6.1 Items, spells, feats, actions and the other entries without art of their own show icons from the user's
  own Rexard packs, never Foundry's or Paizo's: the Rexard original of the entry's Foundry icon; else its base
  item's icon (a +1 longsword gets the longsword's); else the icon most entries like it clearly share (items:
  same weapon or armor group, consumable category, trait other than rarity, or item type; others: same trait);
  for items, else the most common icon of the items nearest it, even when they don't agree (a potion shows a
  bottle); else its category's icon, so no entry shows the category's symbol while the packs are there.
  `icon-overrides.json` corrects bad picks and picks icons by hand: by Foundry path or entry id, by a learned key
  (`pf2e.equipment.consumable:potion`) and by category (`category:deities`). A category without one shows the
  icon most of its matched entries show. Journal-page categories (GM Screen, archetypes, domains) show their
  category's icon. `icon-matches.tsv` keeps each Foundry icon's match, so an import without the Foundry app (on
  GitHub) picks the same icons.
- R6.2 Creatures and hazards show their art, read on the device from the user's own Paizo pawn, token and
  Battle Cards PDFs (Tabletop Kit's `CreatureArt`); without art the page shows none. The list then shows a
  creature's icon by its family (Tabletop Kit's `CreatureIcons`, the same as Turnkeeper's: a troll, a dragon, a ghost;
  the paw when its traits don't say what it is), and a hazard's category symbol. No Paizo or Foundry
  module art is imported or bundled.
- R6.2a Equipment shows its art from the user's own item decks (Tabletop Kit's item art) when a card names it,
  in any grade ("Healing Potion (Minor)" shows the Healing Potion card); else its Rexard icon (R6.1).
- R6.2b Deities show their religious symbol from Paizo's Community Use Package (Religious Symbols; for
  Starfinder deities, the Starfinder package first) when it has one by the deity's name, in the list in place
  of the category's symbol and in the top-right corner of the page.
- R6.2c Action icons are Paizo's Pathfinder-Icons font, bundled unaltered under the Paizo Compatibility
  License and kept out of the repository.
- R6.3 Import from Scrollkeeper uses the PDFs Scrollkeeper downloaded where they are, without copying them,
  and picks up new downloads at launch; Add PDFs copies other PDFs into the app. On the Mac and the iPad alike
  it reads Scrollkeeper's folder in the Tableside Toolkit's App Group without asking (scrollkeeper#52), and
  asks for a folder only when that isn't there.
- R6.4 PDFs deleted or moved since they were read are listed as missing in Sourcebooks, and a creature's
  page says which missing PDF its art needs.
- R6.5 The art library is the one Pawn Shop, Turnkeeper and Field Guide share in the Tableside Toolkit's App Group
  (tabletop-kit's shared libraries spec, R1 and R6), so a PDF one of them read shows its art here without being
  read again. The first launch of this version moves the app's own art library in, once; if the move fails, the
  app keeps its own, says so, and tries again at the next launch. A build outside the App Group keeps its own.
- R6.6 Art the user chose or added for a creature in Turnkeeper or Pawn Shop shows on its card and page in place
  of the art matched by its name (shared libraries R3.4, R4.2), for bestiary and custom creatures alike.
- R6.7 The shared library, with the art read from PDFs and the custom creatures, syncs between the user's devices
  through the Tableside Toolkit's iCloud container (tabletop-kit's library sync), in builds that have it and with
  iCloud on; otherwise it stays on the device. A device can show art whose PDF is only on another device.
- R6.8 Art whose picture isn't on the device is downloaded from iCloud when first shown, then drawn. A picture no
  device has uploaded yet is asked for again at most once a minute.
- R6.9 Sourcebooks shows whether the library syncs (with Turn Syncing Back On after its iCloud data was deleted),
  how many downloaded pictures the device keeps (those shown, up to a size, or every picture), and their size,
  with Remove Downloaded Pictures (library sync R2.6).

## R9 Sourcebook lore
No build ships Paizo's Reserved Material (creatures' descriptions, deities' write-ups, the ancestries' and classes'
Details; `docs/lore.md` lists it), so deities' and creatures' lore comes from the user's own PDFs, read on the
device as art is. Lore the Paizo Blog published stays in the import.
- R9.1 A deity's page has a Lore tab when the user's books give it any lore: its setting lines (title, areas of
  concern, edicts, anathema, religious symbol, sacred animal and colors), the introduction of its write-up, and
  its divine intercession (boons and curses). The setting lines and the boons and curses stand in the panel of an
  entry's own details. A Paizo Blog deity's write-up moves from its overview to the tab.
- R9.2 Each part has one source, chosen once for every user (`sourcebooks.json`): the setting lines from Paizo's
  free Divine Mysteries Web Supplement where it lists the deity, else the book with its write-up; the prose from
  the book Foundry credits, else the book whose text opens as Foundry's does; the intercession from the credited
  book, else one written for the current rules, else the free Gods & Magic Web Supplement, noted as written
  before the remaster.
- R9.3 Text read from PDFs keeps no stray capitals from Paizo's display fonts, joins lines into paragraphs, and
  leaves out page numbers, chapter tabs and first-edition source tags.
- R9.4 A PDF is recognized by its file or folder name as Paizo and Scrollkeeper name them, a `PZO…` SKU in its
  name, or its own copyright line, so a renamed copy bought anywhere works.
- R9.5 Sourcebooks (sidebar toolbar; File ▸ Sourcebooks…, ⇧⌘A) lists every book lore comes from and what it
  supplies, with a check mark once processed. A book the user owns in Scrollkeeper for the Mac shows Download, which
  has Scrollkeeper download it and open it in Field Guide. On the iPad and iPhone, Download brings Scrollkeeper forward
  to download it, and Field Guide reads it when the user is back and the download is complete; a book already
  downloaded shows Process, which is Import from Scrollkeeper. Where Scrollkeeper is gone or takes no links (before
  2.0.1), it says to download it in Scrollkeeper. What the user owns comes
  from Scrollkeeper's library list in the Tableside Toolkit's App Group, on the iPad and the Mac alike, and on the
  Mac also from asking Scrollkeeper. A free one shows Get, its download page. No link to buy
  a book is offered. A picker filters the list to All, Processed, Not Processed or Not Downloaded (All at first,
  then the last choice), and says so when the filter leaves no book. Not Downloaded lists the unprocessed books the
  user owns in Scrollkeeper but hasn't downloaded there; it's offered once Scrollkeeper's list of titles is in. The screen calls reading a book for lore "processing" it.
  A search field narrows the list to the books with every word typed in their name, or in another name they go by, in
  any order, within the picker's choice; while searching, only the sourcebooks show.
  While it reads, it names the book and says how many are left, and PDFs can be added: one added then is read after
  the current book.
- R9.6 Each book's lore is kept with its PDF's digest and date, the reader's version and when it was read, so a
  later sync between devices can keep the newest; a newer reader reads books again.
- R9.7 A creature's lore is the paragraphs its book prints before its stat block, then its family's
  introduction under the family's name. Monster Core and Monster Core 2 remaster Bestiaries 1–3: a creature from
  any of them takes its lore from the first of them read that prints it (Monster Core, Monster Core 2, the book
  Foundry credits, the other Bestiaries), whichever order the books were read in. An adventure's creature whose
  lore is a bestiary creature's (`sourcebooks.json`) takes that creature's.
- R9.7a Lore from the user's books ends by naming the book it was read from; a deity's with parts from several
  books names each, except one the note about the older rules names already. An ancestry's or class's says so
  before the rules part of its Details.
- R9.8 A sample sourcebook for each game (placeholder text under real creatures', deities', ancestries' and classes'
  names, laid out as Paizo's books are) lets App Review and anyone without the books try it: Field Guide Sample
  Monster Core for Pathfinder, Field Guide Sample Alien Core for Starfinder. Each covers entries at the top of its
  game's lists, and prints its bestiary's stat blocks (Monster Core's, Alien Core's) with Paizo blog art. Every
  write-up in them opens with "This lore has been imported from the sample PDF." A sample's lore goes only to its
  own game's entries, the same ones on every launch, and comes after any real book's. Sourcebooks lists the
  samples only until the user has processed a book of their own; their lore still stands in after that.
- R9.9 An ancestry's or class's Details keep their rules from the import (key attribute and Hit Points, mechanics,
  heritages, initial proficiencies, class features) and show the setting's prose (introduction, You Might...,
  Others Probably..., Physical Description, Society, Beliefs, Names, Roleplaying) from the book that introduces it,
  in its place on the page, with bullets and labeled lines as printed; until that book is read, a note there names
  it.
- R9.11 While a book is processed, the window's toolbar says which, wherever the user is; a book Scrollkeeper hands
  over is read for lore and art side by side. The Sourcebooks screen says a book isn't in the library only when
  Scrollkeeper's list says so.
- R9.10 Text read from books has no words broken in two or run together, no hyphens left from line breaks, no
  paragraphs split mid-sentence and no stray characters; pictures and sidebars don't interrupt it.

## R8 Battle cards
- R8.1 A creature's or complex hazard's page shows its stat block, written like an item's page, and switches
  between [Stats | Lore], its lore from the user's books (R9.7); the choice is remembered. A creature without lore
  shows only its stats. A simple hazard has no battle card and shows only its page. On an imported page, its
  items, spells and Strike traits link to their entries and trait pages, as the battle card's did.
- R8.2 A button at the page's lower right, shown for a few seconds when the page opens, after a tap on the page (another tap hides it) or while the
  pointer is over that corner, and always to VoiceOver, Switch Control and the Mac's keyboard navigation, shows the
  battle card (Tabletop Kit's interactive card, in the Rexard style, as in Turnkeeper) full screen. Voice Control's
  "Tap Battle Card" reaches it while hidden, and View > Show Battle Card (Shift-Command-B) does from the keyboard. There, a tap on an empty part shows its icons: one turns the card over to
  its back, the creature's art in a backdrop chosen by its traits, with its name; its close icon, a pinch in or
  Escape closes it. Without art, or when its PDF is missing, the card has no back and no icon to turn it over; art
  chosen for the creature that isn't on this device yet counts as art.
- R8.3 Linked words and trait or condition tags on the card open their glossary entries in popovers, two
  deep, instead of showing the icons. Links on the page open their entries in popovers too (R5.3).
- R8.4 Custom creatures from the shared creature library (shared libraries R4.3) are listed with their game's
  bestiary, complex hazards with its hazards, among the other entries by name, with their level, rarity, size,
  traits and "Custom" as their source. They are found by name in the list (with Search Text on too) and in Search
  Everything. Their page shows their stat block as R8.1 says, with the battle card full screen (R8.2). The name and size the library's row holds are shown over the
  stat block's, so a rename or size set in Pawn Shop shows here. One without a stat block (a custom pawn made in
  Pawn Shop) isn't listed until Turnkeeper gives it one. Changes made in the other apps show within a second.
  Field Guide shows custom creatures but doesn't edit them: making and editing stat blocks stays in Turnkeeper.

## R7 The app
- R7.1 iPadOS 18 or later, in every orientation, iOS 18 or later on the iPhone, and macOS 15 or later. Pushing a version tag makes GitHub
  build the universal Mac app with the same data as a local build and attach its disk image to the release.
  The disk image is signed with the Developer ID and notarized, so macOS opens it without a warning.
- R7.2 Everything works offline.
- R7.3 An About screen (the app menu's About Field Guide on the Mac, the sidebar's About button on the iPad, and on
  the iPad also About Field Guide in the menu bar, in a window of its own) shows
  the notice Paizo's Community Use Policy requires, the Paizo Compatibility License's trademark line, credits for
  the compendium text, the religious symbols, the Rexard art and the action icon font, and a link for reaching the
  author. It also lists the full texts of the licenses the bundled content requires: the Open Game License and the
  ORC License (the compendium text), each naming every book under it that the entries and
  battle cards come from, the Apache License for Roboto Condensed and the SIL Open Font License for
  Gelasio. The README carries the same notices.
- R7.4 The Mac app is a full Mac app, not only a developer build. Its window opens at 1280 by 820 points. A Go
  menu has Search Everything (⌘F), Back (⌘[, as R5.3 says) and Pathfinder (⌘1) and
  Starfinder (⌘2); File has Sourcebooks… (⇧⌘A). The README says how to install the disk image from a
  release, and how to open an older release, which isn't notarized.
- R7.5 The Mac app runs in the App Sandbox, without a paid Apple developer account. Its first sandboxed launch
  moves the art library and settings an earlier version kept into the sandbox. PDFs added before show as missing
  until their folder is picked again (Import from Scrollkeeper…), which restores them. It reads only the files and
  folders the user picks, and remembers them across launches and updates.
- R7.6 On the iPhone the app shows one screen at a time: categories (with the system switch and Search
  Everything), the list, and the entry, each going back to the one before. It starts on the categories, so a new
  user sees them all, and switching the system stays there; tapping a category opens its list. The list's toolbar has Search
  Everything, which opens as a sheet that closes when a match or Show All is opened. Sheets have no minimum size.

## R10 Style
- R10.1 Style is Painted or Flat, kept per device, Painted when never chosen. Painted wears Tabletop Kit's painted
  skins (tabletop-kit PaintedSkins): Parchment for Pathfinder and Starship for Starfinder, following the system
  switch. Flat is the look from before the skins. Style is in the View menu on the Mac and in the sidebar's ⋯ menu
  (with About) on the iPad and the iPhone.
- R10.2 The skins' art comes from the user's Rexard packs at import, like the cards' art. Without every piece of a
  skin the app is Flat and Style isn't offered.
- R10.3 A skin changes how a screen is painted, not what is on it or where (tabletop-kit R5a). Painted lists put
  each entry on a banner (Parchment) or a hexagonal plate (Starship); pages, lore and link popovers lie on the
  skin's panel in its ink. One exception: in Painted, an entry's page shows its name on a plate and its level on a
  pennant or hexagon above the page, in place of the page's own name, which doesn't scroll with the page; the action glyph stays on the page.
- R10.4 Chosen Flat, battle cards draw without the Rexard art; in Painted, or Painted without the skins' art, they
  keep it. A card shown full screen keeps its own look in either style.

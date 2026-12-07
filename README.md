# Field Guide

[![CI](https://github.com/scooper4711/field-guide/actions/workflows/ci.yml/badge.svg)](https://github.com/scooper4711/field-guide/actions/workflows/ci.yml)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=scooper4711_field-guide&metric=alert_status)](https://sonarcloud.io/summary/new_code?id=scooper4711_field-guide)
[![Coverage](https://sonarcloud.io/api/project_badges/measure?project=scooper4711_field-guide&metric=coverage)](https://sonarcloud.io/summary/new_code?id=scooper4711_field-guide)
[![GitHub Release](https://img.shields.io/github/v/release/scooper4711/field-guide)](https://github.com/scooper4711/field-guide/releases)
[![GitHub Downloads](https://img.shields.io/github/downloads/scooper4711/field-guide/total)](https://github.com/scooper4711/field-guide/releases)
[![Platforms](https://img.shields.io/badge/platforms-macOS%2015%2B%20%7C%20iPadOS%2018%2B%20%7C%20iOS%2018%2B-informational)](./Package.swift)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)

Looking up a rule, a spell or a monster at the table usually means a laptop, a website that needs a signal,
or a stack of books.

Field Guide is an iPad, iPhone and Mac app that carries the Pathfinder and Starfinder compendium, offline: actions,
creatures, equipment, feats, hazards, spells, conditions, ancestries, classes, deities and more. Search as you
type, filter by level, rarity, traits and source, and follow the links from one entry to the next. Creatures can be
shown as battle cards with art from your own pawn and Battle Cards PDFs, and equipment with art from your item
decks.

The content comes from the Foundry VTT pf2e system repository, under the ORC License and the Open Game License.
See `docs/specs/field-guide/` for the requirements and design.

## Installing a release

On the Mac, download the disk image from the [releases page](https://github.com/scooper4711/field-guide/releases),
open it and drag Field Guide to Applications.

Releases are signed with the Developer ID and notarized by Apple, so macOS opens them like any other app. Older
releases aren't, and macOS blocks them the first time:

1. Open Field Guide once. macOS says it cannot be opened; click Done.
2. Open System Settings › Privacy & Security and scroll down to the message about Field Guide.
3. Click Open Anyway and confirm.

After that it opens normally. To build the iPad and iPhone app yourself, use `make ipad-install` (see Updating).

## Use
- Pick Pathfinder or Starfinder at the top of the sidebar, then a category: Actions, Bestiary, Campaign
  Features, Equipment, Feats, Hazards, Spells, Conditions, Ancestries, Heritages, Backgrounds, Classes or
  Deities.
- Field Guide is painted by default: parchment for Pathfinder and a starship console for Starfinder, from Rexard's
  art. Style picks Painted or Flat, the plain system look: the View menu on the Mac, the sidebar's Style menu on the
  iPad and iPhone.
- Search names as you type; the sort menu also searches the entries' text, and sorts by level.
- Filters narrow by level, rarity, traits, source and each category's own (spell rank, tradition and
  casting time, item type, feat category, creature size and more).
- Links in an entry open the linked entry, and traits open their description; Back returns.
- A creature's or hazard's page shows its stat block like an item's, with its lore a tab away when there is
  some; a tap on the page (or the pointer at its lower right) shows the button that opens its battle card full
  screen, which turns over to the creature's art.
- Custom creatures you made in [Turnkeeper](https://github.com/scooper4711/turnkeeper) are in the Bestiary too,
  with pages of their own, and art you gave a creature in Turnkeeper or Pawn Shop shows on its card. The art
  library is the one those apps share, so a PDF any of them read shows its art here.
- A deity's **Lore** tab shows its edicts, anathema and other lines, its write-up and its divine intercession,
  read from your own Paizo sourcebooks: Divine Mysteries and other Lost Omens books, and Paizo's free Divine
  Mysteries and Gods & Magic Web Supplements.
- **Sourcebooks** (sidebar toolbar) lists the books lore comes from, with a check mark once read; on the Mac, a
  book you own in Scrollkeeper can be downloaded from there. It also reads creature art from your own Paizo
  pawn, token and Battle Cards PDFs, and item art from your item decks (Potions & Talismans, Magic Armaments, Alchemy, Guns, Gears, Relics, Deck
  of Endless Treasure, and Weapons & Armor, sold as pictures), shown on equipment in place of the Rexard icon:
  Import from Scrollkeeper uses the PDFs Scrollkeeper downloaded where they are, in the folder the Tableside
  Toolkit apps share, and new downloads there are picked up at launch; Add PDFs copies other files in. PDFs that
  were deleted from Scrollkeeper are listed as missing, and creatures that lose their art say which PDF it
  needs. With iCloud on, the art syncs to your other devices as pictures, downloaded when first shown, so a PDF
  read on the Mac shows its art on the iPad; Sourcebooks shows how much room the downloaded pictures take.
- On the Mac, the Go menu has Search Everything (⌘F), Back (⌘[) and Pathfinder and Starfinder (⌘1, ⌘2), View
  has Show Battle Card (⇧⌘B) on a creature's page, and File has Sourcebooks… (⇧⌘A).
- Import from Scrollkeeper reads Scrollkeeper's downloads without asking where they are, on the Mac and, with
  Scrollkeeper 2.0, on the iPad. Earlier versions of Scrollkeeper for the iPad kept them in On My iPad ▸
  Scrollkeeper, which is still offered when the shared folder isn't there. PDFs imported from there show as
  missing once Scrollkeeper 2.0 moves them; Import from Scrollkeeper again restores them.

## Updating
`make update` switches `pf2e.release` to pf2e's newest release, imports again and installs on the iPad. Run it
on a Mac with the Foundry app, which the import needs to match icons that are new to `icon-matches.tsv`. Commit
`pf2e.release`, `import.sha256` and `icon-matches.tsv` afterward. The pf2e update workflow on GitHub makes the
same switch when run by hand, and builds the next patch version into a draft release when the compendium
changed, but without the Foundry app it can't match new icons. The steps on their own:

- `make import` reads the pf2e release named in `pf2e.release`, which it downloads into `build/pf2e` (set
  `PF2E_REPO` to read your own checkout), and writes `Generated/`: `catalog.sqlite`, the icons, the fonts,
  `import-report.md` (what could not be converted), `Creatures/` (the battle cards' creatures, by Tabletop
  Kit's `CreatureImport`) and `CardArt/` (the cards' UI art, copied from your Rexard packs in
  `REXARD_PACKS`, default `~/git/rexard-packs`). Deities show their religious symbols from Paizo's Community Use
  Package in `COMMUNITY_USE` (default `~/git/tableside-toolkit/community-use-artwork`). Action icons use Paizo's Pathfinder-Icons
  font from the `Artwork` submodule (`ARTWORK`). No creature art is imported; the app reads it from your PDFs.
  Icons are your own Rexard pictures standing in for Foundry's (`.build/field-guide-import/icon-map.tsv` lists
  each pick and why); to correct one, add `"<Foundry path or entry id>": "<file in the packs>"` to
  `icon-overrides.json`. `icon-matches.tsv` keeps each Foundry icon's match for imports without the Foundry
  app, such as GitHub's.
  `cwebp` (`brew install webp`) shrinks the icons.
  The import always leaves out the setting's lore: creatures' descriptions, deities' write-ups and the ancestries'
  and classes' Details. Neither the ORC License nor the Community Use Policy covers reproducing that text, so no
  build ships it. Lore from the Paizo Blog stays: the Community Use Policy lets a free project use the blog's
  text. The app reads deities' and creatures' lore from the user's own sourcebooks instead (Sourcebooks in the
  sidebar); `docs/lore.md` lists what is left out and where it comes back from.
- `make ipad-install` builds the iPad and iPhone app with `Generated/` inside and installs it on a connected
  iPad (`IPAD=<name>` picks another device, such as an iPhone with Developer Mode on). Put
  your team in `ios/Local.xcconfig` (`DEVELOPMENT_TEAM = …`); a free team's signature lasts 7 days, so
  reinstall weekly.
- `make run` builds `build/Field Guide.app` and opens it. `FIELD_GUIDE_SELECT=<entry id>`
  opens an entry at launch. `make install` builds the Mac app and moves it to /Applications (the build copy is
  removed so Finder launches the installed one). `make dmg` builds `build/Field Guide.app` and `build/Field-Guide-<version>.dmg`.
  Pushing a `v*` tag builds the universal app on GitHub from the same pf2e release and the `Artwork`
  submodule, and attaches its disk image to the release.

## Artwork

The `Artwork/` folder is a private Git submodule ([toolkit-artwork](https://github.com/scooper4711/toolkit-artwork)).
Clone with `git clone --recursive`, or run `git submodule update --init` after cloning. Its contents are
licensed and not redistributable. Without access to it, the build still works and falls back to built-in
artwork; without the painted look's pieces it is Flat, and Style isn't offered. The action icons are Paizo's Pathfinder-Icons font, used unaltered under the
[Paizo Compatibility License](https://paizo.com/licenses/compatibility).

## Tableside Toolkit

Field Guide is part of the Tableside Toolkit, free apps for the Mac, iPad and iPhone for running Pathfinder and
Starfinder games in person. Like any good toolkit, each one grants a +1 item bonus to game prep.

- [Scrollkeeper](https://github.com/scooper4711/scrollkeeper) keeps your Paizo library in order and downloads your
  purchases.
- [Pluck](https://github.com/scooper4711/pluck) gets the art, text and stat blocks out of a PDF.
- [Pawn Shop](https://github.com/scooper4711/pawn-shop) prints just the pawns you need, single-sided, from your
  pawn PDFs.
- [Mapsmith](https://github.com/scooper4711/mapsmith) prints battle maps at true scale on ordinary paper.
- [Turnkeeper](https://github.com/scooper4711/turnkeeper) builds encounters and runs initiative at the table, with
  the battle card of whoever's turn it is.
- **Field Guide** carries the Pathfinder and Starfinder compendium, offline.
- [Chronicle Keeper](https://github.com/scooper4711/chronicle-keeper) keeps a record of your Organized Play
  characters: their sessions, XP, level, reputation and Fame.

## Supporting the project

The app is free and always will be. If it saves you time and you would like to say thanks, you can leave a
tip on [Ko-fi](https://ko-fi.com/coop207627). A donation is entirely optional and unlocks nothing.

## Paizo notices

Field Guide uses trademarks and/or copyrights owned by Paizo Inc., used under Paizo's Community Use Policy
([paizo.com/licenses/communityuse](https://paizo.com/licenses/communityuse)). We are expressly prohibited from
charging you to use or access this content. Field Guide is not published, endorsed, or specifically approved by
Paizo. For more information about Paizo Inc. and Paizo products, visit [paizo.com](https://paizo.com).

Pathfinder and Starfinder are registered trademarks and copyrights of Paizo Inc.

The compendium text comes from the [pf2e system for Foundry VTT](https://github.com/foundryvtt/pf2e) and is used
under the ORC License and the Open Game License 1.0a. The deities' religious symbols are from Paizo's Community Use
Package. The Pathfinder Society and Starfinder Society emblems are trademarks of Paizo Inc. The Roboto Condensed font is by Google, under the Apache License 2.0, and the Gelasio font by the Gelasio
Project Authors, under the SIL Open Font License 1.1. The same notices and credits, with the licenses' full texts,
are in the app's About screen (the app menu on the Mac, the sidebar's About button on the iPad). Contact: [Field
Guide's issues on GitHub](https://github.com/scooper4711/field-guide/issues).

## Test
`make test`, `make lint` and `make coverage` (80% of lines and regions in `FieldGuideKit` and
`CompendiumImport`). The importer's tests run against a small fake repository, so they need no Paizo data.

`scripts/store-screenshots.sh <folder>` makes the App Store's iPhone, iPhone Duo and 13-inch iPad screenshots on
fresh simulators, after `make import`. It adds Valeros (`scripts/store/valeros.json`) as a custom creature for his
page, with his Community Use art in its header. `scripts/mac-store-screenshots.sh <folder>` makes the Mac's nine, the
same as the iPad's, with Tabletop Kit's `store-screenshots-mac.sh`. It needs a desktop session, Screen Recording and
Accessibility for the terminal, and ImageMagick. Quit Field Guide first: the script builds a copy with its own bundle
ID and sandbox, so it never touches your library or settings.

## Layout
- `Sources/FieldGuideKit`: the catalog model, its SQLite store and list filtering
- `Sources/CompendiumImport`, `Sources/FieldGuideImport`: the importer
- `Sources/FieldGuideUI`: SwiftUI shared by the iPad and the Mac; the battle cards, bestiary and creature art
  store come from [Tabletop Kit](https://github.com/scooper4711/tabletop-kit); `Sources/FieldGuide`: the Mac app;
  `ios/`: the iPad project

## License

The code is under the [MIT License](LICENSE). The game text, art and fonts the app imports or bundles keep their
own licenses; see Paizo notices above.

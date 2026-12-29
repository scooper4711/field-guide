# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Deities can be filtered by sanctification, divine attribute, divine skill and favored weapon
- In the Bestiary, a creature without art has an icon for what it is, such as a dragon, a troll or a ghost.
  The paw print is left for beasts and for the few creatures whose traits don't say

### Changed
- A new app icon: a closed book with a ribbon, on the same red
- Actions named for a creature or option, such as (Horned Dragon) Apex Dominance, are named Apex Dominance
  (Horned Dragon) and listed under A. Horned Dragon becomes a trait to filter by, which links to its creature where
  there is one, and (Mythic) becomes the Mythic trait
- In the Parchment style, the chosen row in a list has a red line inside its gold edge, so it is easier to see
- On iPhone and iPad, Style and About are in the ⋯ menu; on the Mac, Style is with the sidebar items in the View menu
- On iPhone and iPad, a book you own in Scrollkeeper has a Download button in Sourcebooks: Scrollkeeper opens and
  downloads it, and Field Guide reads it when you come back. One that is already downloaded has a Process button
- Sourcebooks has a search field, which finds a book by any words of its name
- On iPhone and iPad, About shows the version and build, and links to the privacy policy
- While your sourcebooks are read, Sourcebooks names the book and says how many are left, and you can add more PDFs
- The license texts in About name every book the rules come from, Starfinder's too
- A trait you can tap for its explanation has a dotted line under it, like the links in the text
- When a creature's page opens, the button for its battle card shows for a few seconds, so you know it's there. A tap on
  the page still brings it back
- Lore from your sourcebooks names the book it was read from. A deity's edicts and other lines, and its boons and curses,
  stand apart from the text, as the stats on its Overview do
- On the iPad and the Mac, the Pathfinder and Starfinder switch shows once: in the sidebar, or above the list while the
  sidebar is hidden
- Clear Filters and Done in the filters look like buttons, and so does Clear Filters beside the count
- Filters with up to 16 values are menus, where more than 12 used to be a field to type in: Source for Pathfinder's
  ancestries and Starfinder's feats, Traits for Starfinder's hazards, and Casting Time for Starfinder's spells
- On the Mac, the categories stay visible when you choose the first entry, and stay hidden once you have hidden them

### Fixed
- On the Mac, clearing a search in a long list, such as the Bestiary or Feats, no longer freezes the app for about
  a minute. The entry you had chosen stays in view
- On iPhone and iPad, the suggestions of a filter you type in, such as Traits, no longer open behind the keyboard
- The Hryngar, Athamaru, Coatl and Ysoki traits open their explanation on every creature that has them. On 21 pages
  they did nothing
- On iPhone, an entry's page no longer has two identical back arrows. The second one shows only after you open a
  link, as a curved arrow that returns to the entry the link was on
- On iOS 18 with a light screen, the titles and search fields of the painted styles are light instead of nearly black
  on their dark background
- On iOS 18 with a light screen, the title of a painted page stays light when you go back to it. It turned black
- The text of creatures' abilities and of the actions, spells and other rules they link to no longer says "save" or
  "check" twice, as in "a Will save against class DC save against your class DC"
- Sourcebooks says so when iCloud refuses part of your library. It said that everything was up to date
- An item deck sold as pictures that is read again keeps an item whose name can't be read this time
- On iPad, the filters open in a sheet as tall as they are, instead of one with empty space above and below them
- In the painted styles on a light screen, No Results is light on the dark list instead of nearly black, and it
  names what you searched for
- The battle card of a creature without art has no flip button anymore, which only led to an empty back
- On iPhone and iPad, the text of a page follows the system's text size, as the lists do
- The note after a creature's AC, such as (22 with shed scales), no longer stands in two pairs of parentheses, on its
  page and its battle card
- On a battle card, 81 more explanations show the rules they quote from another entry. That text was missing
- An item deck whose card names can't be read isn't counted as read anymore, and you can add it again. Reading such a
  deck again no longer takes away its items
- On iPhone and iPad, a creature's or item's page no longer stays empty until its picture is there, such as while a PDF
  of art is read. The text shows first, and the picture follows
- On an iPad held upright, the categories show on the first launch after an install too. Only the list of spells and an
  empty page did
- A tap on a creature's page shows its battle card button on a busy device too. When the device was slow, one tap could
  count as two, which showed the button and hid it again at once
- A page you are reading keeps its place when its lore changes, because its book was read again or lore came from
  another device. It went back to the top
- In Sourcebooks, the buttons at the top stand under each other when they don't fit side by side, as on an
  iPhone or with large text. They broke inside words
- On iPhone, the switch between a page's Overview and Lore, or Details, is no longer squeezed to its first letters by a
  long name
- Field Guide no longer spends a long time after each launch finding out which book each creature is from, which kept
  the buttons in Sourcebooks disabled
- Seven deities and faiths in Starfinder Player Core and GM Core, such as Pharasma and the Green Faith, have their edicts
  and other lines apart from their description
- Lore from your sourcebooks reads the same on every device. On a device without a book's fonts, deities' stat
  lines ran into their description, creatures' lore could hold parts of stat blocks, and labels such as Popular Edicts
  weren't set apart. Your books are read again once, where Field Guide still finds the PDF
- A sourcebook that can't be read again because its PDF was moved or deleted says so in Sourcebooks, so you can add the
  PDF again
- On every device, a deity's spells that go on to a second line are no longer cut off or mixed into its description
- Reading a sourcebook is guarded against a crash in macOS's and iOS's PDF reader, seen once in another app: a line
  that can't be read is left out, and Field Guide goes on
- Organized Play entries show their own icons, such as a feather for the Venture-Officer Handbook, instead of nearly
  all showing the same scroll
- On iPad, the filters open in a sheet in the middle of the screen, closed with Done, instead of a popover that
  covered their own button and the search field
- On iPhone and iPad, a link's popover opens toward the larger part of the page, with Open beside the link, so
  Open no longer moves away while the linked page loads
- A creature's own abilities follow the Actions list's names too: Drain Soul Cage (Lich), not (Lich) Drain Soul
  Cage, and Remove a Condition with the mythic trait instead of (Mythic) in its name
- Names with an accent, such as Ōmukade or Déjà Vu, are listed among their letters instead of after Z, and a custom
  creature named after one no longer lands at the end of the Bestiary
- Names with quotes, such as "Lucky" Lanks, sort as if the quotes weren't there, instead of above every other entry
- On Parchment, the rules diagrams' outlines, arrows and result bars are darker, so they stand out from the page
- A size tag's white text is easier to read on its green
- On the Mac, a link's popover grows to show the linked page instead of only its heading
- On iPhone and iPad, iOS no longer ends Field Guide while it starts in the background: a long list, such as
  feats, could take over the 10 seconds iOS allows
- In the painted styles, the empty side of the iPad (Choose an Entry) and the empty Search Everything sheet on the
  iPhone have the painted background too, and the iPad's clock is readable beside them

## [2.1.0] - 2026-12-08

### Added
- Painted style: parchment for Pathfinder and a starship console for Starfinder, with Flat as a choice (View menu on
  the Mac, the sidebar's Style menu on the iPad and iPhone)
- Custom creatures from the shared libraries appear in the Bestiary and Hazards with their stat blocks
- Art chosen in Turnkeeper or Pawn Shop shows on cards and thumbnails
- Art pictures whose PDF is on another device download from iCloud when shown, and Sourcebooks has the shared sync
  settings
- Entries from outside the catalog are listed with its own, and found by Search Everything
- Organized Play: the Pathfinder Society and Starfinder Society guides and the Venture-Officer Handbook from
  Lorespire, readable offline, one page per entry in guide order, with links between them that open at the
  heading they point at

### Changed
- Creatures and hazards, custom ones too, show their stat block like an item's page, with [Stats | Lore]; the
  battle card opens full screen from a button at the lower right, which shows after a tap on the page or while
  the pointer is over it, or with Shift-Command-B. Strike traits link to their pages, and a
  creature's items to their entries (except a custom creature's)
- Switching between Pathfinder and Starfinder clears the filters and keeps your search
- Search Everything's matches are painted like a category's list
- Organized Play shows the Pathfinder Society or Starfinder Society emblem instead of three people
- Filters open in a popover sized to what they hold. Type part of a trait or source to find it; short lists are
  buttons or a menu. Traits and traditions can match all the chosen ones or any of them
- Entries without an icon of their own show a fitting one instead of their category's symbol: an item takes the
  icon of items like it, by its traits too, so a potion shows a bottle, and each category has an icon for the rest
- The GM Screen list is grouped under its sections: Playing the Game, Running the Game and the others
- Links that open a web page or mail end in an arrow (↗); links to other pages of the Field Guide don't
- A link to another entry opens it in a popover beside the link. Open shows the entry in its category's list, and
  Back returns to where you were, as in a browser

### Fixed
- On an iPhone or iPad, Field Guide is no longer closed by iOS while it saves your library as you switch away
- Class, ancestry and archetype details show every feature's and feat's text, instead of empty headings
- On a new install, an iPad in portrait shows the categories instead of hiding them
- On the Mac, Search Everything keeps the keyboard as you type, instead of losing it after the first letter
- On an iPhone, the page a link opens fits the screen instead of being cut off at both sides
- The list shows the whole row of the entry you open from a link or a search, instead of leaving it out of sight

[2.1.0]: https://github.com/scooper4711/field-guide/releases/tag/v2.1.0

## [2.0.1] - 2026-11-21

### Fixed
- Read PDF lines without their pictures' text attachments
- Use tabletop-kit's shared application launcher
- Show the About screen from the iPad's menu bar

### Changed
- Require tabletop-kit 1.12.0
- Update tabletop-kit to 1.11.4
- Time out CI jobs instead of waiting 6 hours
- Require tabletop-kit 1.11.3
- Require tabletop-kit 1.11.2
- Pin the GitHub actions to commit hashes
- Run the tests on the self-hosted Mac mini
- Require tabletop-kit 1.11.1
- Require tabletop-kit 1.11.0
- Require tabletop-kit 1.10.0
- Require tabletop-kit 1.9.0
- Require tabletop-kit 1.8.1
- Require tabletop-kit 1.8.0
- Require tabletop-kit 1.7.0
- Run the tests on the macOS 26 runner again
- Require tabletop-kit 1.6.0
- Require tabletop-kit 1.5.0
- Require tabletop-kit 1.4.1
- Run the tests on GitHub's macOS 27 runner
- Check for picture characters in the test body, not a trait
- Run the picture test only where PDFKit reads pictures as characters
- Require tabletop-kit 1.4.0
- Drop the AI disclosure rule from CONTRIBUTING
- Specify About in the iPad's menu bar

[2.0.1]: https://github.com/scooper4711/field-guide/releases/tag/v2.0.1

## [2.0.0] - 2026-11-13

### Added
- Hide the sample sourcebooks once a book of your own is processed
- Know the user's Scrollkeeper titles from its shared library list
- Add a Starfinder sample sourcebook and mark the samples' lore
- Filter sourcebooks to those owned in Scrollkeeper but not downloaded
- Say processed for sourcebooks, and filter the list by it
- Read Scrollkeeper's App Group folder on iOS
- Move the Journals pages where they belong
- Remove the Remaster Changes section
- Illustrate the sample sourcebook's creatures
- Build Field Guide for the Mac App Store

### Fixed
- Hang stat block wrapped lines and embed action icons
- Drop the alpha channel from the iOS App Store icon
- Refuse to build with an out-of-date Generated/
- Show the entry count above the list on iOS
- Open Device Hub after starting the iPad simulator
- Show every column on the iPad while no entry is chosen
- Keep the battle card's text its size on a phone

### Changed
- Update the Artwork submodule
- Stop the weekly pf2e update
- Save the icon matches for pf2e 8.7.0 and sf2e 1.7.0
- Look for the skipped journal in the fake repository's folder
- Allow Community Use art and ORC rules text in the demo files
- Say what deleting the app leaves on a Mac
- Rewrap the review notes line
- Say where the review notes live

[2.0.0]: https://github.com/scooper4711/field-guide/releases/tag/v2.0.0

## [1.2.0] - 2026-10-20

### Added
- Run Field Guide on the iPhone

### Fixed
- Open the sidebar for Search Everything on the iPad
- Start the iPhone on the categories

[1.2.0]: https://github.com/scooper4711/field-guide/releases/tag/v1.2.0

## [1.1.2] - 2026-10-20

### Added
- Run the Mac app in the App Sandbox

### Fixed
- Keep the game picker's size steady under the pointer
- Restore missing PDFs by picking their folder again
- Bundle the universal binary from where SwiftPM built it

### Changed
- Run the weekly pf2e update off the hour
- Specify the Mac app in the App Sandbox
- Watch every pf2e file the import reads
- Gate releases on the coverage check, as CI does

[1.1.2]: https://github.com/scooper4711/field-guide/releases/tag/v1.1.2

## [1.1.1] - 2026-10-15

### Fixed
- Find cwebp on PATH before Homebrew's folders

[1.1.1]: https://github.com/scooper4711/field-guide/releases/tag/v1.1.1

## [1.1.0] - 2026-10-15

### Added
- Add the Mac's Go menu, Art from PDFs command and window size
- List the bundled licenses on the About screen
- Bundle the license texts the app's content requires

### Fixed
- Resolve SonarCloud medium and high findings
- Give the action glyphs a generic fallback font
- Work out damage formulas instead of showing them raw

### Changed
- Add CI, SonarCloud, release and platform badges
- Declare each variable on its own line
- Exclude asset catalogs from SonarCloud analysis
- Flatten closures nested more than two deep
- Grant write access per job in the pf2e update
- Add CI with SonarCloud analysis
- Update the import fingerprint
- Update Tabletop Kit to 0.14.2
- Specify working out and describing damage formulas
- Explain installing the Mac app and its menu shortcuts
- Specify the Mac app's menus, window and install steps
- Say the toolkit is Mac apps, two also on the iPad
- Credit the Roboto Condensed and Gelasio fonts
- Specify the license texts on Field Guide's About screen
- Rename the suite the Tableside Toolkit

[1.1.0]: https://github.com/scooper4711/field-guide/releases/tag/v1.1.0

## [1.0.0] - 2026-10-14

### Added
- Initial release

[1.0.0]: https://github.com/scooper4711/field-guide/releases/tag/v1.0.0

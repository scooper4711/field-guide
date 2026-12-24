# Lore sync: design

## Merge rule (`SourcebookLore`)
`BookRecord.isPreferred(over:)`, which a book's lore (`BookLore`) and its places (`BookPlaces`) share, decides between two records of one book: with the same digest, only a higher
`readerVersion` wins; otherwise compare `sourceDate` (nil is oldest), then `readerVersion`, then `importedAt`. `LoreStore.merge(_:)` applies
it to records from another device, keeps the local `location` when the digests match, saves, and returns the titles
that changed. `readIfNew` skips a book whose stored record has a `readerVersion` above `BookReader.version`.
It also skips a PDF of an older edition than a record from another device (one without a `location`), which would win
again at every sync; a book read here gives way to any PDF put in its place. Adding such an older PDF by hand says "No
new sourcebooks found."

A raised `BookReader.version` reads books again at launch (`addNewFiles`): those in the watched folders, then those the
user chose one by one, found by the record's `location`. A book whose PDF isn't found keeps its record until a device
that has the PDF reads it, or the user adds it again. Version 5 changes how a book is read, not the record, so apps up
to 2.1.0, which read with version 4, show its records and keep them over their own reading of the same PDF. With two
editions of a book, an app of either version can win, by the edition.

`LoreStore`'s reads (`addFiles`, `importFolder`, `addNewFiles`) go to the store once a book, so
syncing and the pages get their turn in between, and save each book as it finishes, then report it to `LoreSync`, which
queues it: reading many books takes minutes, and closing the app loses only the one being read. When it is sent is the
engine's choice, so nothing depends on it: `LoreSyncState` remembers which reading of each book (digest and reader
version) the server last confirmed, and whenever syncing starts, each book that differs from that is queued. That also
covers books read while iCloud was off. At
launch (`SourcebookModel.launch`) the stored lore is shown and syncing starts before books are read, so the pages have
their lore meanwhile and what is read at launch is queued too.

## Records (`LoreSync`)
`LoreRecordCoder` maps a `BookLore` to a `CKRecord` of type `BookLore`, and a `BookPlaces` to one of type `PlaceLore`,
in the zone `Lore` and back. Both types have the same fields:

| Field | Type | Holds |
|---|---|---|
| record name | | `book-` or `places-` + SHA-256 of the title, so any title makes a valid name |
| `format` | Int64 | the layout of the fields and the JSON (`LoreRecordCoder.format`); records from before it have none, which is 1 |
| `title` | String | the book's title |
| `sourceDigest` | String | the PDF's SHA-256 |
| `sourceDate` | Date | the PDF's date, when it has one |
| `readerVersion` | Int64 | the `BookReader.version` or `PlaceReader.version` that read it |
| `importedAt` | Date | when it was read |
| `lore` | CKAsset | the record as JSON, without `location` |

The lore is an asset because a bestiary's creature lore can pass a record's 1 MB limit. The plain fields repeat the
provenance so a record can be judged without downloading the asset.

### Later formats (#248)
A record whose `format` is above this version's is neither merged nor saved over. Its change tag is remembered like
any other's, so a save would be accepted: `LoreSyncState.laterRecords` keeps its name, and `record(for:)` gives no
record for it and drops the pending save. Versions up to 2.2.0's first builds don't know the field: they can still
save over a later format. CloudKit keeps the fields a save doesn't name, so such a save should leave the later `format`
above a record of format 1 (from Apple's documentation, not tried). The next format must therefore show in the JSON
too, not only in the field.

### Fetching again
An earlier version drops a record type it doesn't know, and this one a later format, but the engine's change token
moves past them, so they wouldn't come again after an update. `LoreRecordCoder.fetchVersion` is raised with each
version that reads more. While the saved state has a lower one, `LoreSync` fetches the whole zone at launch, page by
page beside the engine, and merges it by the usual rule. The engine keeps its state: without one it would start as on
a new device and upload every book. A fetch that breaks off starts over at the next launch. The
zone is also fetched again after a damaged file was set aside (`LoreStore.hasStartedOver`), since the engine's token is
past the books that file held. The store says so only at the launch that set the file aside: if iCloud isn't available
at that very launch, the books come back when they are read again, or when iCloud is turned on anew. The steps are named as in
tabletop-kit's `SyncZoneHandler`, for the move to its engine (#267).

## Engine (`LoreSync`)
`LoreSyncEngine` wraps `CKSyncEngine` over the private database of `iCloud.io.github.scooper4711.FieldGuide`:

- Its state serialization is saved to `lore-sync-state.plist` next to `lore.json` after each state update.
- The first start saves the `Lore` zone.
- Titles a read changes become `.saveRecord` pending changes; `nextRecordZoneChangeBatch` builds their records from
  the store.
- Fetched records are decoded and merged into the store; the model refreshes.
- A `serverRecordChanged` failure is settled with the merge rule (`LoreConflict.resolve`): when the local record wins,
  it is saved again over the server's record (keeping its change tag); otherwise the server's is merged.
- `zoneNotFound` saves the zone and the record again. A deleted zone (the user reset iCloud data) re-uploads every
  book.

The decisions are pure functions over records (`LoreConflict`, `LoreRecordCoder`), so tests cover them without
CloudKit; the engine only moves records.

## Turning it on
`CKContainer(identifier:)` stops the app when the entitlement is missing, so the engine starts only when the
Info.plist has `LoreSyncContainer` and `CKContainer.accountStatus()` is `.available`. Builds write that key only with
the entitlements:

- iPad and iPhone: `ios/FieldGuide.entitlements` (CloudKit container, `aps-environment`), and `ios/Info.plist`,
  which Xcode merges into the Info.plist it generates, for `LoreSyncContainer` and the `remote-notification`
  background mode (custom keys can't be `INFOPLIST_KEY_` settings). `make ipad-simulator` builds unsigned, so it
  leaves `ios/Info.plist` out.
- Mac: `scripts/build-app.sh` calls `scripts/add-icloud-entitlements.sh` when it signs for the team and has a
  Developer ID provisioning profile with iCloud (`PROVISIONING_PROFILE`; the release workflow decodes it from the
  `DEVELOPER_ID_PROVISIONING_PROFILE` secret). It runs tabletop-kit's script of the same name, which adds the iCloud
  and push entitlements, `com.apple.application-identifier` and `com.apple.developer.team-identifier`, embeds the
  profile and checks that it allows the environment; then it writes `LoreSyncContainer`.

### Environments
CloudKit keeps a Development and a Production database per container, and they don't see each other. iPad builds
installed from Xcode use Development; TestFlight and App Store builds use Production. The Mac build uses Production
only for the App Store (`CHANNEL=appstore`) or with `ICLOUD_ENVIRONMENT=Production`; any other Mac build uses
Development, like an iPad installed from Xcode. Before a release,
deploy the schema to Production in the CloudKit Console.

## Privacy
The privacy policy says lore syncs through the user's private iCloud database. The App Privacy answer stays "Data Not
Collected": data kept only in the user's own iCloud isn't collected.

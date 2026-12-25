#!/bin/sh
# Imports both systems from the pf2e repository into Generated/, with the Organized Play guides, which it downloads
# from Lorespire into build/lorespire first (scripts/fetch-lorespire.sh).
#
# PF2E_REPO      a pf2e system repository to read instead of the release in pf2e.release, which is fetched
#                into build/pf2e (scripts/fetch-pf2e.sh); release builds always use that release
# FOUNDRY_APP    the Foundry app's public folder, for core icons; without it, icon-matches.tsv stands in
# REXARD_PACKS   the folder holding the user's Rexard packs, for the entries' icons, the battle cards' and the
#                painted skins' art
#                (default ~/git/rexard-packs)
# COMMUNITY_USE  the folder holding Paizo's Community Use Package, for the deities' religious symbols
#                (default ~/git/tableside-toolkit/community-use-artwork)
# ARTWORK        the toolkit-artwork checkout, for Paizo's Pathfinder-Icons font (default the Artwork submodule)
#
# Neither creature art nor the setting's lore (creatures' descriptions, deities' write-ups, the ancestries' and
# classes' Details) is imported: the app reads them from the user's own PDFs.
set -eu

cd "$(dirname "$0")/.."

if [ -z "${PF2E_REPO:-}" ]; then
    scripts/fetch-pf2e.sh build/pf2e
    PF2E_REPO=build/pf2e
else
    echo "Reading $PF2E_REPO; release builds read $(cut -d ' ' -f 2- pf2e.release) instead." >&2
fi
FOUNDRY_APP="${FOUNDRY_APP:-/Applications/Foundry Virtual Tabletop.app/Contents/Resources/app/public}"
REXARD_PACKS="${REXARD_PACKS:-$HOME/git/rexard-packs}"
COMMUNITY_USE="${COMMUNITY_USE:-$HOME/git/tableside-toolkit/community-use-artwork}"
ARTWORK="${ARTWORK:-Artwork}"

command -v cwebp >/dev/null || echo "cwebp is not installed (brew install webp); the icons will stay PNG."

echo "Copying the licenses the bundled content requires..."
# The About screen lists every file here (Tabletop Kit's LicenseText.all(in:)), titled by its name. The import adds
# Lorespire's, and the ORC and OGL notices, which name the books the entries come from.
mkdir -p Generated/Licenses
# The import writes these two and stops when it can't: until then, the earlier ones stay.
find Generated/Licenses -type f ! -name "ORC License.md" ! -name "Open Game License.md" -delete
cp Resources/Licenses/* Generated/Licenses/
echo "Downloading the Organized Play guides from Lorespire..."
scripts/fetch-lorespire.sh build/lorespire
swift build -c release --product FieldGuideImport
"$(swift build -c release --show-bin-path)/FieldGuideImport" --pf2e "$PF2E_REPO" --foundry-app "$FOUNDRY_APP" \
    --rexard "$REXARD_PACKS" \
    --symbols "$COMMUNITY_USE/Community Use Package- Religious Symbols" \
    --starfinder-symbols "$COMMUNITY_USE/Community Use Package- Starfinder Religious Symbols" \
    --artwork "$ARTWORK" --lorespire build/lorespire --out Generated
echo "Copying the battle cards' art from $REXARD_PACKS..."
swift run -c release CardArtImport "$REXARD_PACKS" Generated/CardArt
# The painted skins' art, with the levels' pennant and hexagon. A skin missing any piece isn't offered: the app stays
# Flat.
echo "Copying the painted skins' art from $REXARD_PACKS..."
rm -rf Generated/SkinArt
swift run -c release SkinArtImport --with levels "$REXARD_PACKS" Generated/SkinArt
# The skins as data, for Field Guide on Android: written after the art, into its folder.
swift run -c release FieldGuideSkinsExport Generated/SkinArt/skins.json
# The pf2e update workflow compares this to decide whether a new pf2e release changes anything Field Guide shows.
scripts/fingerprint.sh > import.sha256
echo "See Generated/import-report.md for what could not be converted."

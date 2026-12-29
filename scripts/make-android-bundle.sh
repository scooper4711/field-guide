#!/bin/bash
# Packs what Field Guide for Android reads from an import into one archive, laid out like this checkout, with a
# manifest. Agreed with Lena (field-guide-android); the format is in field-guide-bundle's README.
#
#   scripts/make-android-bundle.sh <output folder>
#
# Writes <output folder>/field-guide-bundle.tar.gz and prints the release tag it belongs under,
# bundle-<VERSION>-<build>. Run it after scripts/import.sh; CardArt and Creatures are left out (no battle cards
# on Android).
set -euo pipefail

cd "$(dirname "$0")/.."
[[ $# -eq 1 ]] || { echo "Usage: scripts/make-android-bundle.sh <output folder>" >&2; exit 64; }
output="$1"

for path in Generated/catalog.sqlite Generated/Images Generated/Fonts Generated/Licenses \
    Generated/SkinArt/skins.json Sources/FieldGuideUI/Resources/entry.css \
    Sources/SourcebookLore/Resources/sourcebooks.json; do
    [[ -e "$path" ]] || { echo "Making the Android bundle failed: $path is missing; run scripts/import.sh" >&2; exit 1; }
done

version="$(scripts/version.sh marketing)"
build="$(scripts/version.sh build)"
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT

python3 - "$version" "$(git rev-parse HEAD)" > "$staging/manifest.json" <<'PYTHON'
import json, sqlite3, sys
resolved = json.load(open("Package.resolved"))
kit = next(pin for pin in resolved["pins"] if pin["identity"] == "tabletop-kit")["state"]["version"]
commit, *releases = open("pf2e.release").read().split()
catalog = sqlite3.connect("file:Generated/catalog.sqlite?mode=ro", uri=True)
manifest = {
    "fieldGuideVersion": sys.argv[1],
    "fieldGuideCommit": sys.argv[2],
    "kitVersion": kit,
    "pf2eRelease": {"commit": commit, "releases": releases},
    "catalogSchema": catalog.execute("PRAGMA user_version").fetchone()[0],
    "skinsFormat": json.load(open("Generated/SkinArt/skins.json"))["format"],
}
print(json.dumps(manifest, indent=2))
PYTHON

mkdir -p "$output"
COPYFILE_DISABLE=1 tar -czf "$output/field-guide-bundle.tar.gz" --exclude .DS_Store \
    -C "$staging" manifest.json \
    -C "$PWD" Generated/catalog.sqlite Generated/Images Generated/Fonts Generated/Licenses Generated/SkinArt \
    Sources/FieldGuideUI/Resources/entry.css Sources/SourcebookLore/Resources/sourcebooks.json

# The parts Field Guide for Android's fetch-bundle.sh checks for.
listing="$(tar -tzf "$output/field-guide-bundle.tar.gz")"
for part in manifest.json Generated/catalog.sqlite Generated/Images/ Generated/Fonts/ Generated/Licenses/ \
    Generated/SkinArt/skins.json Sources/FieldGuideUI/Resources/entry.css \
    Sources/SourcebookLore/Resources/sourcebooks.json; do
    grep -qxF "$part" <<< "$listing" || { echo "Making the Android bundle failed: it lacks $part" >&2; exit 1; }
done
echo "bundle-$version-$build"

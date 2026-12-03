#!/usr/bin/env bash
# Makes Field Guide's App Store screenshots: the StoreScreenshots UI test on a fresh iPhone, iPhone Duo and 13-inch
# iPad simulator, with Valeros (scripts/store/valeros.json, ORC stats) in the shared library as a custom creature and
# his Community Use art on the back of his card. The painted skins' art must be imported into Generated first.
#
# Usage: scripts/store-screenshots.sh <out-dir>
#   writes <out-dir>/{iphone,iphone-duo,ipad}-<n>-<name>.png, as tableside-store's field-guide/screenshots/ios/en-US
#
# COMMUNITY_USE  the Community Use Package folder (default ~/git/tableside-toolkit/community-use-artwork)
# DEVICES        which sets to make (default "iphone iphone-duo ipad")
set -euo pipefail
cd "$(dirname "$0")/.."

OUT_DIR="${1:?usage: scripts/store-screenshots.sh <out-dir>}"
COMMUNITY_USE="${COMMUNITY_USE:-$HOME/git/tableside-toolkit/community-use-artwork}"
STORE_ART="$(cd "$COMMUNITY_USE" && pwd)/Community Use Package- Iconics/Fighter - Valeros.png"
DEVICES="${DEVICES:-iphone iphone-duo ipad}"
BUNDLE_ID=io.github.scooper4711.FieldGuide
GROUP=group.io.github.scooper4711.tableside
VALEROS_ID=5A1E0505-0000-4000-8000-000000000003
WORK="$PWD/tmp/store-screenshots"
CLONE=""

fail() { echo "store-screenshots failed: $1" >&2; exit 1; }
[[ -f "$STORE_ART" ]] || fail "no Valeros art at $STORE_ART"
[[ -d Generated/SkinArt ]] || fail "import the painted skins' art first (scripts/import.sh)"

cleanup() { [[ -z "$CLONE" ]] || { xcrun simctl shutdown "$CLONE" > /dev/null 2>&1; xcrun simctl delete "$CLONE"; }; }
trap cleanup EXIT

model() {
    case "$1" in
        iphone) echo "iPhone 18 Pro" ;;
        iphone-duo) echo "iPhone Duo" ;;
        ipad) echo "iPad Pro 13-inch (M5)" ;;
        *) fail "unknown device set $1" ;;
    esac
}

simulator_id() {
    xcrun simctl list devices available | sed -nE 's/^ *(.*) \(([0-9A-F-]{36})\) \(.*$/\1|\2/p' \
        | awk -F'|' -v name="$1" '$1 == name { id = $2 } END { print id }'
}

build() {
    echo "Building for testing..."
    xcodebuild build-for-testing -project ios/FieldGuide.xcodeproj -scheme FieldGuide-iPad \
        -destination "generic/platform=iOS Simulator" -derivedDataPath "$WORK/build" > "$WORK/build.log" 2>&1 \
        || { tail -n 30 "$WORK/build.log"; fail "the build failed"; }
}

# Usage: prepare <model>; a fresh clone with the app installed and Valeros in its shared library.
prepare() {
    local source app library
    source="$(simulator_id "$1")"
    [[ -n "$source" ]] || fail "no simulator named $1 is installed"
    CLONE="$(xcrun simctl clone "$source" "Field Guide store screenshots $$")"
    xcrun simctl erase "$CLONE"
    xcrun simctl bootstatus "$CLONE" -b > /dev/null
    xcrun simctl status_bar "$CLONE" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
        --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
    app="$(find "$WORK/build/Build/Products" -maxdepth 2 -name '*.app' \
        | grep -v UITests | head -n 1)"
    xcrun simctl install "$CLONE" "$app"
    # The app makes the shared library on its first launch.
    # A busy Mac can take a while to register the app it just installed.
    for _ in $(seq 30); do xcrun simctl launch "$CLONE" "$BUNDLE_ID" > /dev/null 2>&1 && break; sleep 2; done
    library="$(xcrun simctl get_app_container "$CLONE" "$BUNDLE_ID" "$GROUP")/Tableside/Library.sqlite"
    for _ in $(seq 60); do has_library "$library" && break; sleep 1; done
    xcrun simctl terminate "$CLONE" "$BUNDLE_ID" || true
    has_library "$library" || fail "the app made no shared library"
    sqlite3 "$library" "INSERT OR REPLACE INTO customCreatures (id, record, changed, modified, name, game, size)
        VALUES ('$VALEROS_ID', CAST(readfile('scripts/store/valeros.json') AS BLOB), 1, 0, 'Valeros', 'pathfinder', 'medium')"
}

# Usage: has_library <file>; whether the app has made the library's tables yet.
has_library() { [[ -f "$1" ]] && sqlite3 "$1" "SELECT count(*) FROM customCreatures" > /dev/null 2>&1; }

# Usage: shoot <set>
shoot() {
    local pictures="$WORK/$1" name
    rm -rf "$pictures"
    mkdir -p "$pictures"
    prepare "$(model "$1")"
    echo "Taking the $1 screenshots..."
    TEST_RUNNER_SCREENSHOT_DIR="$pictures" TEST_RUNNER_STORE_ART="$STORE_ART" \
        xcodebuild test-without-building -project ios/FieldGuide.xcodeproj -scheme FieldGuide-iPad \
        -destination "platform=iOS Simulator,id=$CLONE" -only-testing:FieldGuideUITests/StoreScreenshots \
        -derivedDataPath "$WORK/build" > "$WORK/$1.log" 2>&1 || { tail -n 30 "$WORK/$1.log"; fail "the $1 tour failed"; }
    cleanup
    CLONE=""
    for picture in "$pictures"/*.png; do
        name="$(basename "$picture")"
        cp "$picture" "$WORK/final/$1-$name"
    done
}

rm -rf "$WORK/final"
mkdir -p "$WORK/final"
build
for set in $DEVICES; do shoot "$set"; done
mkdir -p "$OUT_DIR"
# A set's older pictures go first, so a renamed shot doesn't leave its old one for the upload. The digit keeps
# "iphone" from matching "iphone-duo".
for set in $DEVICES; do rm -f "$OUT_DIR/$set"-[0-9]*.png; done
cp "$WORK"/final/*.png "$OUT_DIR"/
ls "$OUT_DIR"

#!/usr/bin/env bash
# Makes Field Guide's Mac App Store screenshots, the same nine as the iPad's (scripts/store-screenshots.sh), with
# tabletop-kit's store-screenshots-mac.sh. It builds a copy of the app for the screenshots (STORE_SCREENSHOTS=1: its
# own bundle ID and sandbox, so it never touches the real app's library or settings), gives that copy a shared
# library with Valeros (scripts/store/valeros.json, ORC stats) and his Community Use art, and takes each shot.
# It needs a desktop session, and Screen Recording and Accessibility for the terminal. Field Guide must not be
# running: the copy has the same name.
#
# Usage: scripts/mac-store-screenshots.sh <out-dir>
#   writes <out-dir>/mac-<n>-<name>.png, as tableside-store's field-guide/screenshots/macos/en-US
#
# COMMUNITY_USE  the Community Use Package folder (default ~/git/tableside-toolkit/community-use-artwork)
# KIT            the tabletop-kit checkout whose script takes the pictures (default ../tabletop-kit)
# SHOTS          which shots to take, by number (default "1 2 3 4 5 6 7 8 9")
set -euo pipefail
cd "$(dirname "$0")/.."

OUT_DIR="${1:?usage: scripts/mac-store-screenshots.sh <out-dir>}"
COMMUNITY_USE="${COMMUNITY_USE:-$HOME/git/tableside-toolkit/community-use-artwork}"
STORE_ART="$COMMUNITY_USE/Community Use Package- Iconics/Fighter - Valeros.png"
CAPTURE="${KIT:-../tabletop-kit}/scripts/store-screenshots-mac.sh"
SHOTS="${SHOTS:-1 2 3 4 5 6 7 8 9}"
APP="build/Field Guide.app"
BUNDLE_ID=io.github.scooper4711.FieldGuide.StoreScreenshots
# The copy's sandbox can only read its own container, so its library and art go in the container's tmp.
CONTAINER="$HOME/Library/Containers/$BUNDLE_ID/Data/tmp"
LIBRARY="$CONTAINER/store-group/Tableside/Library.sqlite"
VALEROS_ID=5A1E0505-0000-4000-8000-000000000003
STEPS="$PWD/scripts/store/mac"
FOOT=60

WYVERN=Compendium.pf2e.pathfinder-monster-core.Actor.5iqkL9Me5164H7NY
DRAGON=Compendium.sf2e.alien-core-bestiary.Actor.5vXec1yLAA0L44im
STAFF=Compendium.pf2e.equipment-srd.Item.opfpl1JmKgrfds9P
FIREBALL=Compendium.pf2e.spells-srd.Item.sxQZ6yqTn0czJxVd
STINKING_CLOUD=Compendium.pf2e.spells-srd.Item.GKpEcy9WId6NJvtx
LASER_PISTOL=Compendium.sf2e.equipment.Item.qIgcUV22LaDCzmb2
BOW_OF_SUN_SLAYING=Compendium.pf2e.equipment-srd.Item.fqOcjvpOdIIAx0k5
VALEROS="custom.$VALEROS_ID"

fail() { echo "mac-store-screenshots failed: $1" >&2; exit 1; }

main() {
    [[ -f "$STORE_ART" ]] || fail "no Valeros art at $STORE_ART"
    [[ -x "$CAPTURE" ]] || fail "no $CAPTURE: set KIT to a tabletop-kit checkout"
    command -v magick > /dev/null || fail "ImageMagick isn't installed (brew install imagemagick)"
    ! pgrep -x FieldGuide > /dev/null || fail "Field Guide is running; quit it first"
    trap remove_copy EXIT
    STORE_SCREENSHOTS=1 SIGNING_IDENTITY=- scripts/build-app.sh > /dev/null
    prepare_library
    mkdir -p "$OUT_DIR"
    local shot
    for shot in $SHOTS; do take "$shot"; done
    ls "$OUT_DIR"
}

# Unregisters and removes the copy, as make install does, so Finder and Spotlight don't open it for Field Guide.
remove_copy() {
    # A shot that failed may have left the copy running. (Asked only then: telling an app to quit can launch it.)
    ! pgrep -x FieldGuide > /dev/null || osascript -e "tell application id \"$BUNDLE_ID\" to quit" > /dev/null 2>&1 \
        || true
    local _
    for _ in $(seq 30); do pgrep -x FieldGuide > /dev/null || break; sleep 1; done
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
        -u "$APP" 2> /dev/null || true
    rm -rf "$APP"
}

# A launch of the copy makes its shared library; Valeros goes in once the app has quit.
prepare_library() {
    open -a "$PWD/$APP" --env FIELD_GUIDE_GROUP_CONTAINER="$CONTAINER/store-group"
    local _
    for _ in $(seq 60); do has_library && break; sleep 1; done
    osascript -e "tell application id \"$BUNDLE_ID\" to quit"
    for _ in $(seq 30); do pgrep -x FieldGuide > /dev/null || break; sleep 1; done
    has_library || fail "the app made no shared library"
    sqlite3 "$LIBRARY" "INSERT OR REPLACE INTO customCreatures (id, record, changed, modified, name, game, size)
        VALUES ('$VALEROS_ID', CAST(readfile('scripts/store/valeros.json') AS BLOB), 1, 0, 'Valeros', 'pathfinder',
        'medium')"
    cp "$STORE_ART" "$CONTAINER/valeros.png"
}

has_library() { [[ -f "$LIBRARY" ]] && sqlite3 "$LIBRARY" "SELECT count(*) FROM customCreatures" > /dev/null 2>&1; }

# Usage: take <number>
take() {
    case "$1" in
        1) steps="show-sidebar leave-search" shoot 1-categories "$FIREBALL" spells ;;
        2) steps="show-sidebar leave-search" shoot 2-stat-block-painted "$WYVERN" bestiary ;;
        3) steps="show-sidebar leave-search" shoot 3-stat-block-flat "$WYVERN" bestiary pf2e flat ;;
        4) steps="show-sidebar leave-search" shoot 4-stat-block-starfinder "$DRAGON" bestiary sf2e ;;
        5) steps="show-sidebar leave-search" shoot 5-item-flat "$STAFF" equipment pf2e flat ;;
        6) spell_popover ;;
        7) steps="show-sidebar leave-search" shoot 7-item-starfinder "$LASER_PISTOL" equipment sf2e ;;
        8) valeros_art ;;
        9) search_and_filters ;;
        *) fail "there is no shot $1" ;;
    esac
}

# Usage: [steps="<step>..."] shoot <name> <entry> <category> [system] [style]; the app at the entry, by default
# Painted Pathfinder, after the sourcebook check and the named steps (scripts/store/mac/<step>.applescript).
shoot() {
    local name="$1" entry="$2" category="$3" system="${4:-pf2e}" style="${5:-painted}" step
    echo "Taking mac-$name..."
    local before="$PWD/tmp/mac-store-screenshots/steps.applescript"
    mkdir -p "$(dirname "$before")"
    cat "$STEPS/settle.applescript" > "$before"
    for step in ${steps:-}; do cat "$STEPS/$step.applescript" >> "$before"; done
    BEFORE_CAPTURE="$before" LAUNCH_ENV="FIELD_GUIDE_GROUP_CONTAINER=$CONTAINER/store-group
FIELD_GUIDE_STORE_ART=$CONTAINER/valeros.png FIELD_GUIDE_SELECT=$entry" SETTLE_SECONDS="${SETTLE_SECONDS:-8}" \
        "$CAPTURE" "$APP" "$OUT_DIR/mac-$name.png" -creatureView card -system "$system" -style "$style" \
        -category "$category"
    FOOT=60
    [[ "${KEEP_RUNNING:-0}" == 1 ]] || wait_for_quit "$name"
}

# The kit's script captures only the app's window, and a popover is a window of its own, so these shots keep the
# app open, put its window at the foot of the screen (where a popover opens upward, inside it), and capture the
# screen there.
spell_popover() {
    KEEP_RUNNING=1 steps="show-sidebar leave-search" shoot 6-spell-popover "$STINKING_CLOUD" spells
    to_foot_of_screen
    click_at 845 806 # Sickened 1, in the spell's Success line
    capture_area 6-spell-popover
}

valeros_art() {
    KEEP_RUNNING=1 steps=show-sidebar shoot 8-valeros-art "$VALEROS" bestiary
    to_foot_of_screen
    # Custom creatures after Ō sort to the end of the list (#150); a search shows him on his own.
    search_names Valeros
    click_at 720 672 # his card, which shows its buttons
    click_at 1366 120 # Flip Card
    capture_area 8-valeros-art
}

# Usage: search_names <text>; the list's own search, in the toolbar.
search_names() {
    click_at 1340 26
    osascript -e "tell application \"System Events\" to tell process \"Field Guide\"
keystroke \"$1\"
key code 36
end tell"
    sleep 3
}

search_and_filters() {
    KEEP_RUNNING=1 steps=show-sidebar shoot 9-search-and-filters "$BOW_OF_SUN_SLAYING" equipment
    to_foot_of_screen
    search_names bow
    click_at 606 26 # Filters
    # Two rarities, a multiple choice. (A click doesn't move the typing from the list's search to the Traits field.)
    click_at 600 148 # Uncommon
    click_at 728 148 # Rare
    capture_area 9-search-and-filters
}

to_foot_of_screen() {
    # The bottom of the screen's visible part, above the Dock, in the top-left coordinates windows are placed in.
    FOOT="$(osascript -l JavaScript -e 'ObjC.import("AppKit"); const screen = $.NSScreen.mainScreen;
        String(Math.round(screen.frame.size.height - screen.visibleFrame.origin.y - 900))')"
    osascript -e "tell application \"System Events\" to tell process \"Field Guide\" to set position of window 1 \
        to {300, $FOOT}"
    sleep 2
    local position
    position="$(osascript -e "tell application \"System Events\" to tell process \"Field Guide\" \
        to get position of window 1")"
    # Before any click: placed elsewhere, the clicks and the picture would land on whatever else is on the screen.
    [[ "$position" == "300, $FOOT" ]] || fail "Field Guide's window is at $position, not 300, $FOOT"
}

# Usage: click_at <x> <y>; a real click at a point of the window, which to_foot_of_screen placed.
click_at() {
    osascript -l JavaScript - "$((300 + $1))" "$((${FOOT:-60} + $2))" > /dev/null <<'JAVASCRIPT'
ObjC.import('CoreGraphics');
function run(argv) {
    const at = $.CGPointMake(Number(argv[0]), Number(argv[1]));
    for (const type of [$.kCGEventLeftMouseDown, $.kCGEventLeftMouseUp]) {
        $.CGEventPost($.kCGHIDEventTap, $.CGEventCreateMouseEvent($(), type, at, $.kCGMouseButtonLeft));
    }
}
JAVASCRIPT
    sleep "${SETTLE_SECONDS:-4}"
}

# Usage: capture_area <name>; the screen where to_foot_of_screen put the window, popovers included, then quits the
# app. It refuses a picture clipped by a small screen, whose corners wouldn't line up with the window's.
capture_area() {
    osascript -l JavaScript -e 'ObjC.import("CoreGraphics"); $.CGWarpMouseCursorPosition($.CGPointMake(60, 600))' \
        > /dev/null
    sleep 1
    local area="$PWD/tmp/mac-store-screenshots/area.png" picture="$OUT_DIR/mac-$1.png"
    screencapture -x -R"300,$FOOT,1440,900" "$area"
    [[ "$(magick identify -format %wx%h "$area")" == "$(magick identify -format %wx%h "$picture")" ]] \
        || fail "the screen around Field Guide's window is too small for mac-$1: it needs 1740x900 points"
    # The kit's capture of the window alone, made first, gives the window's rounded corners: the area would show
    # the desktop in them.
    magick "$area" \( "$picture" -alpha extract \) -compose CopyOpacity -composite "$picture"
    osascript -e "tell application id \"$BUNDLE_ID\" to quit"
    wait_for_quit "$1"
}

# Usage: wait_for_quit <name>
wait_for_quit() {
    local _
    for _ in $(seq 30); do pgrep -x FieldGuide > /dev/null || return 0; sleep 1; done
    fail "Field Guide didn't quit after mac-$1"
}

main

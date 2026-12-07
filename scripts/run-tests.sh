#!/bin/sh
# Runs `swift test` with the given arguments, stops a run that takes longer than TEST_TIME_LIMIT seconds (default
# 600), and runs it once more after such a stop. A run takes 1 to 2 minutes, and about 5 on the busy Mac mini. A test
# process can wait forever on fontd, which makes calls without a timeout and stalls when the Mac is busy; a second run
# usually gets through. The tests are built first, so the limit counts only their run. Exits with the last run's
# status, or 124 when both runs were stopped.
set -u

LIMIT="${TEST_TIME_LIMIT:-600}"
cd "$(dirname "$0")/.." || exit

# Stops a process and everything it started: the hung one is the test runner, a grandchild of `swift test`.
stop_tree() {
    for child in $(pgrep -P "$1"); do stop_tree "$child"; done
    kill -KILL "$1" 2>/dev/null
}

# Runs the tests once; status 124 means the time limit stopped them.
run_once() {
    marker="$(mktemp)"
    rm -f "$marker"
    swift test "$@" &
    tests=$!
    (sleep "$LIMIT" && touch "$marker" && stop_tree "$tests") &
    watchdog=$!
    wait "$tests"
    status=$?
    stop_tree "$watchdog"
    if [ -e "$marker" ]; then
        rm -f "$marker"
        echo "The tests took longer than $LIMIT seconds and were stopped." >&2
        return 124
    fi
    return "$status"
}

# The build must measure coverage when the run does, or `swift test` builds everything again inside the limit.
coverage=""
for argument in "$@"; do
    if [ "$argument" = "--enable-code-coverage" ]; then coverage="$argument"; fi
done
swift build --build-tests --quiet ${coverage:+"$coverage"} || exit $?
run_once "$@"
status=$?
if [ "$status" -eq 124 ]; then
    echo "Running the tests once more." >&2
    run_once "$@"
    status=$?
fi
exit "$status"

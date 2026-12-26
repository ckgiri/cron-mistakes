#!/usr/bin/env bash
# Runs the demos and the wrapper, and compares the results with the README.
cd "$(dirname "$0")" || exit 1
failed=0

check() { # name, expected text, actual text
  if [[ "$3" == *"$2"* ]]; then
    echo "ok    $1"
  else
    echo "FAIL  $1"; echo "      expected: $2"; echo "      got: $3"
    failed=1
  fi
}

out=$(bash demos/overlap.sh)
check "three runs overlap without a lock" "without a lock: 3 runs" "$out"
check "flock lets one run through" "with flock -n: 1 run" "$out"

out=$(bash demos/pipe-exit.sh)
check "a pipe hides the failure" "without pipefail: exit code 0" "$out"
check "pipefail shows it" "with pipefail: exit code 3" "$out"

check "timeout ends with 124" "after the limit: 124" "$(bash demos/time-limit.sh)"
check "names with a dot are left out" "will be run: cleanup" "$(bash demos/dot-in-name.sh)"

out=$(bash demos/empty-environment.sh)
check "the terminal finds the tool" "terminal: report written" "$out"
check "a short PATH does not" "not found" "$out"
check "the full path works" "full path: report written" "$out"

if [[ "$(readlink -f /bin/sh)" == *dash ]]; then
  check "RANDOM is empty in dash" "in sh: 0 0 0" "$(bash demos/random-in-sh.sh)"
fi

when() { python3 demos/when.py "$1" "$2" '2026-03-01 00:00' | xargs; }
check "star in the minute field" "03:00 Sun 2026-03-01 03:01" "$(when '* 3 * * *' 2)"
check "*/45 leaves uneven gaps" "00:00 Sun 2026-03-01 00:45 Sun 2026-03-01 01:00" "$(when '*/45 * * * *' 3)"
check "both day fields mean either" \
  "2026-03-06 09:00 Sat 2026-03-07 09:00 Mon 2026-03-09 09:00 Mon 2026-03-16" "$(when '0 9 1-7 * 1' 9)"
check "*/2 runs on the 31st and the 1st" "2026-03-31 00:00 Wed 2026-04-01" "$(when '0 0 */2 * *' 17)"

LOCK_DIR=$(mktemp -d); export LOCK_DIR
trap 'rm -rf "$LOCK_DIR"' EXIT
job() { bash examples/safe-job.sh "$@"; }

out=$(job a 5s true; echo "code $?");            check "wrapper: success" "code 0" "$out"
out=$(job a 5s sh -c 'exit 7'; echo "code $?");  check "wrapper: keeps the exit code" "code 7" "$out"
out=$(job a 1s sleep 9; echo "code $?");         check "wrapper: time limit" "longer than 1s" "$out"
job b 5s sleep 2 > /dev/null &
sleep 0.5
out=$(job b 5s true; echo "code $?");            check "wrapper: skips an overlapping run" "code 75" "$out"
wait
out=$(job b 5s true; echo "code $?");            check "wrapper: lock is free again" "code 0" "$out"
out=$(job b 2>&1; echo "code $?");               check "wrapper: explains itself" "code 64" "$out"

exit "$failed"

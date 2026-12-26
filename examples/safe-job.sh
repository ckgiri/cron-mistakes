#!/usr/bin/env bash
#
# Runs one command: never twice at once, never longer than a limit,
# with a line in the log at the start and the end.
#
#   safe-job.sh NAME LIMIT COMMAND [ARGUMENTS...]
#   safe-job.sh sync-orders 10m /opt/shop/bin/sync-orders
#
# LOCK_DIR  where the lock file goes (default: /run/lock)
# PING_URL  if set, the exit code is reported to $PING_URL/<exit code>,
#           which is the format that Healthchecks.io understands

set -uo pipefail

if [ "$#" -lt 3 ]; then
  echo "usage: safe-job.sh NAME LIMIT COMMAND [ARGUMENTS...]" >&2
  exit 64
fi

name=$1
limit=$2
shift 2

log() { printf '%s [%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$name" "$*"; }

lock="${LOCK_DIR:-/run/lock}/$name.lock"
exec 9>"$lock" || exit 73

if ! flock -n 9; then
  log "skipped: the previous run is still going"
  exit 75
fi

log "start"
SECONDS=0
timeout -k 30 "$limit" "$@"
status=$?

case $status in
  0)   log "done after ${SECONDS}s" ;;
  124) log "stopped: longer than $limit" ;;
  *)   log "failed with exit code $status after ${SECONDS}s" ;;
esac

if [ -n "${PING_URL:-}" ]; then
  curl -fsS -m 10 --retry 3 -o /dev/null "$PING_URL/$status" || log "could not reach the monitoring"
fi

exit "$status"

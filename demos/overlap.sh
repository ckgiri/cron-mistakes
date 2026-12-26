#!/usr/bin/env bash
# Mistake 3: a slow job is started again before it has finished.
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

# shellcheck disable=SC2016  # the inner shell expands it
job='echo started >> "$0"; sleep 1'

for _ in 1 2 3; do sh -c "$job" "$dir/plain" & done
wait
for _ in 1 2 3; do flock -n "$dir/lock" sh -c "$job" "$dir/locked" & done
wait

echo "without a lock: $(wc -l < "$dir/plain") runs at the same time"
echo "with flock -n: $(wc -l < "$dir/locked") run"

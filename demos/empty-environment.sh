#!/usr/bin/env bash
# Mistake 1: a tool that your terminal finds and cron does not.
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

printf '#!/bin/sh\necho "report written"\n' > "$dir/make-report"
chmod +x "$dir/make-report"
export PATH="$dir:$PATH"

echo "terminal: $(sh -c make-report 2>&1)"
echo "like cron: $(env -i PATH=/usr/bin:/bin sh -c make-report 2>&1)"
echo "full path: $(env -i PATH=/usr/bin:/bin sh -c "$dir/make-report" 2>&1)"

#!/usr/bin/env bash
# Mistake 18: run-parts on Debian and Ubuntu leaves out names with a dot.
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

printf '#!/bin/sh\necho hello\n' | tee "$dir/backup.sh" > "$dir/cleanup"
chmod +x "$dir/backup.sh" "$dir/cleanup"

echo "in the folder: $(cd "$dir" && echo *)"
echo "will be run: $(run-parts --test "$dir" | xargs -n1 basename | xargs)"

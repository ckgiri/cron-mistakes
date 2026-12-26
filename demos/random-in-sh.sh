#!/usr/bin/env bash
# Mistake 13: RANDOM exists in Bash and is empty in dash,
# which is /bin/sh on Debian and Ubuntu.
# shellcheck disable=SC2016  # the inner shell expands it
line='echo "$((RANDOM % 600)) $((RANDOM % 600)) $((RANDOM % 600))"'

echo "/bin/sh is $(readlink -f /bin/sh)"
echo "seconds to wait in sh: $(sh -c "$line")"
echo "seconds to wait in bash: $(bash -c "$line")"

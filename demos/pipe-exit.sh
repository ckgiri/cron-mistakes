#!/usr/bin/env bash
# Mistake 6: the pipe reports only the result of its last command.
failing_dump() { return 3; }

failing_dump | gzip > /dev/null
echo "without pipefail: exit code $?"

set -o pipefail
failing_dump | gzip > /dev/null
echo "with pipefail: exit code $?"

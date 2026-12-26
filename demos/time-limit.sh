#!/usr/bin/env bash
# Mistake 7: a job that hangs is stopped by timeout, with exit code 124.
timeout 1 sleep 60
echo "exit code after the limit: $?"

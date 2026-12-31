#!/bin/sh
# shellcheck disable=SC3040
if (set -o pipefail) 2>/dev/null; then set -euo pipefail; else set -eu; fi
printf 'User: %s (effective UID %s)\n' "$(id -un)" "$(id -u)"
printf 'Host: %s | kernel: %s\n' "$(uname -n)" "$(uname -r)"
date -u '+UTC: %Y-%m-%dT%H:%M:%SZ'
df -h /
free -h
if ! command -v docker >/dev/null 2>&1; then
    echo 'Docker: CLI unavailable'
elif docker info >/dev/null 2>&1; then
    echo 'Docker: daemon reachable'
else
    echo 'Docker: daemon unreachable or permission denied'
fi

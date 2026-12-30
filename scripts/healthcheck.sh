#!/bin/sh
# shellcheck disable=SC3040
if (set -o pipefail) 2>/dev/null; then set -euo pipefail; else set -eu; fi
url=${1:-http://localhost:8080}
if ! code=$(curl -sS --max-time 5 -o /dev/null -w '%{http_code}' "$url"); then
    printf 'Request failed: %s\n' "$url" >&2
    exit 1
fi
if [ "$code" != 200 ]; then
    printf 'Expected HTTP 200, got %s from %s\n' "$code" "$url" >&2
    exit 1
fi
printf 'HTTP 200 %s\n' "$url"

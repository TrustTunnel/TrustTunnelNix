#!/usr/bin/env bash
# Verify that store paths resolve in a Cachix binary cache.
#
#   scripts/verify-cache.sh <cache-name> <store-path>...
#   nix build --no-link --print-out-paths ... | scripts/verify-cache.sh <cache-name>
#
# Exits non-zero when a path is missing. CI uses this after the push step,
# because the push step sets continue-on-error.

set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "usage: $0 <cache-name> [<store-path>...]" >&2
  exit 2
fi

cache="$1"
shift

status=0
count=0

verify() {
  local path="$1"
  local name="${path##*/}"
  local hash="${name%%-*}"
  local url="https://${cache}.cachix.org/${hash}.narinfo"
  local code=""

  count=$((count + 1))

  # Retry a few times so a short CDN delay does not fail the job.
  for _ in 1 2 3; do
    code="$(curl -s -o /dev/null -w '%{http_code}' "$url" || true)"
    if [ "$code" = "200" ]; then
      break
    fi
    sleep 5
  done

  if [ "$code" != "200" ]; then
    echo "::error::Not in ${cache} (HTTP ${code:-error}): ${path}" >&2
    status=1
  else
    echo "Found in ${cache}: ${path}"
  fi
}

if [ "$#" -gt 0 ]; then
  for path in "$@"; do
    verify "$path"
  done
else
  while IFS= read -r path; do
    if [ -n "$path" ]; then
      verify "$path"
    fi
  done
fi

if [ "$count" -eq 0 ]; then
  echo "::error::No store paths to verify" >&2
  exit 1
fi

exit "$status"

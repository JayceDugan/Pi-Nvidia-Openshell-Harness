#!/usr/bin/env bash
# Run the pis stub-based test suite (no live gateway needed). Each test file
# sources tests/lib.sh, which isolates HOME/config paths and prepends stub
# openshell/docker/gh/pi/curl/brew binaries to PATH.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FAILED=()

for t in "$ROOT"/test-*.sh; do
  echo "=== $t"
  if ! bash "$t"; then
    FAILED+=("$(basename "$t")")
  fi
done

echo
if [ "${#FAILED[@]}" -gt 0 ]; then
  echo "FAILED test files: ${FAILED[*]}" >&2
  exit 1
fi
echo "all test files passed"

#!/usr/bin/env bash
set -euo pipefail

# Delete all openshell sandboxes in the Error phase.
# Usage:
#   ./prune.sh          # delete errored sandboxes
#   ./prune.sh --dry-run  # list what would be deleted

dry_run=false
if [[ "${1:-}" == "--dry-run" || "${1:-}" == "-n" ]]; then
  dry_run=true
fi

names=$(openshell sandbox list -o json \
  | jq -r '.[] | select(.phase == "Error") | .name')

if [[ -z "$names" ]]; then
  echo "No sandboxes in Error phase. Nothing to do."
  exit 0
fi

echo "Sandbox(s) in Error phase:"
while IFS= read -r name; do
  echo "  - $name"
done <<< "$names"

if $dry_run; then
  echo "(dry run) Nothing deleted."
  exit 0
fi

while IFS= read -r name; do
  echo "Deleting $name..."
  openshell sandbox delete "$name"
done <<< "$names"

echo "Done."

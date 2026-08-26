#!/bin/bash
# Build every agent image. Each directory under agents/ is one agent type;
# provide its own build.sh (build context = the agent dir) to be picked up.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FAILED=()
for agent_dir in "$ROOT"/agents/*/; do
  agent="$(basename "$agent_dir")"
  if [ -f "$agent_dir/build.sh" ]; then
    echo "==> building agent: $agent"
    if ! (cd "$agent_dir" && ./build.sh); then
      FAILED+=("$agent")
    fi
  fi
done

if [ "${#FAILED[@]}" -gt 0 ]; then
  echo "failed to build agents: ${FAILED[*]}" >&2
  exit 1
fi

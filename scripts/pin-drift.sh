#!/usr/bin/env bash
# Package pin drift check: an agent's declared pi package pins
# (pi-config/settings.json "packages") must exactly match its Dockerfile
# pre-install list (the npm install into /sandbox/.pi/agent/npm).
#
# pi's offline package resolution is the reason for the dual source: the
# sandbox gets no registry.npmjs.org egress, so packages are baked in at build
# time. Drift between the two sources is the known startup-failure mode
# (npm 403 / policy_denied from registry.npmjs.org). This check is permanent
# tooling; CI runs it over every agent.
#
# Usage:
#   scripts/pin-drift.sh [agent]   (default: every agent under agents/)
# Exit 0 in sync, 1 on drift or missing files.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

extract_pins() { # $1=settings.json $2=Dockerfile -> "pin\tstatus" per line
  python3 - "$1" "$2" <<'EOF'
import json, re, sys
settings, dockerfile = sys.argv[1], sys.argv[2]
declared = set()
for pkg in json.load(open(settings)).get("packages", []):
    if pkg.startswith("npm:"):
        pkg = pkg[len("npm:"):]
    m = re.match(r"^(.+)@([0-9][^@]*)$", pkg)
    declared.add(pkg)
pins = set()
# Versioned pins only appear in the pre-install npm install (into the agent
# npm dir); global installs are unpinned and carry no @version tokens.
for line in open(dockerfile).read().splitlines():
    if "npm install" in line and " -g " not in line:
        pins |= set(re.findall(r"([a-z0-9][a-z0-9./-]*@[0-9][^\s]*)", line))
        # indented continuation lines of the same RUN
        rest = open(dockerfile).read().splitlines()
        idx = rest.index(line)
        for cont in rest[idx + 1:]:
            if cont.startswith((" ", "\t")) and not cont.lstrip().startswith("RUN"):
                pins |= set(re.findall(r"([a-z0-9][a-z0-9./-]*@[0-9][^\s]*)", cont))
            else:
                break
for pin in sorted(declared | pins):
    if pin in declared and pin in pins:
        print("%s\tin-sync" % pin)
    elif pin in declared:
        print("%s\tmissing-in-Dockerfile" % pin)
    else:
        print("%s\tmissing-in-settings.json" % pin)
EOF
}

check_agent() {
  local agent=$1 dir="$ROOT/agents/$1"
  local settings="$dir/pi-config/settings.json" dockerfile="$dir/Dockerfile"
  if [ ! -f "$settings" ] || [ ! -f "$dockerfile" ]; then
    echo "skip: $agent (no pi-config/settings.json or Dockerfile)"
    return 0
  fi
  local out
  if ! out="$(extract_pins "$settings" "$dockerfile")"; then
    echo "ERROR: could not check agent '$agent' pins" >&2
    return 1
  fi
  if grep -q 'missing-in-' <<< "$out"; then
    echo "DRIFT: agent '$agent' pins disagree:" >&2
    awk '{print "  " $1 " -> " $2}' <<< "$out" >&2
    echo "  fix: sync $dir/pi-config/settings.json with $dir, then rebuild (pis build $agent)" >&2
    return 1
  fi
  echo "ok: $agent package pins in sync"
  return 0
}

DRIFT=0
if [ $# -ge 1 ]; then
  check_agent "$1" || DRIFT=1
else
  for d in "$ROOT"/agents/*/; do
    [ -d "$d" ] || continue
    check_agent "$(basename "$d")" || DRIFT=1
  done
fi
exit "$DRIFT"

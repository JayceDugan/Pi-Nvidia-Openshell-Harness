#!/bin/bash
set -euo pipefail

# Inference goes through https://inference.local (gateway-side routing);
# no credential provider is attached to the sandbox on purpose.

NAME="pi-sandbox"

# Local project to copy into the sandbox. Default: the directory the script
# was invoked from. Override: ./scripts/run_sandbox.sh /path/to/project
# Upload semantics: the directory is copied INTO the sandbox's working dir
# (/sandbox) keeping its basename, so it lands at /sandbox/<basename>.
# This is a one-shot snapshot copy (`.gitignore` respected by default), not a
# live mount. Push again before a session to refresh the copy.
PROJECT_DIR="${1:-$PWD}"
PROJECT_NAME="$(basename "$PROJECT_DIR")"

create_sandbox() {
  openshell sandbox create \
    --name "$NAME" \
    --from pi-sandbox.local/openshell-pi:latest \
    --upload "$PROJECT_DIR" \
    --detach
}

# Current phase of the sandbox, or empty if it doesn't exist.
# Note: on a TTY, openshell may emit control characters before the JSON,
# so locate the first '{' instead of parsing the whole stream.
get_phase() {
  openshell sandbox get "$NAME" -o json 2>/dev/null \
    | python3 -c '
import json, sys
raw = sys.stdin.read()
i = raw.find("{")
if i < 0:
    sys.exit(0)
try:
    print(json.loads(raw[i:]).get("phase", ""))
except Exception:
    pass
' || true
}

phase="$(get_phase)"

if [ -z "$phase" ]; then
  # No sandbox yet — create it.
  create_sandbox
  exit 0
fi

phase_lc="$(printf '%s' "$phase" | tr '[:upper:]' '[:lower:]')"

case "$phase_lc" in
  *error*|*fail*|*crash*)
    echo "Sandbox '$NAME' is in error state ('$phase'). Deleting and recreating..."
    openshell sandbox delete "$NAME"
    create_sandbox
    ;;
  ready|running)
    echo "Sandbox '$NAME' is already running ('$phase')."
    read -r -p "Re-upload $PROJECT_DIR into /sandbox/$PROJECT_NAME? (overwrites sandbox copy) [y/N] " answer
    case "$answer" in
      y|Y|yes|Yes|YES)
        openshell sandbox upload "$NAME" "$PROJECT_DIR" "/sandbox"
        ;;
    esac
    read -r -p "Connect to it? [Y/n] " answer
    case "${answer:-Y}" in
      n|N|no|No|NO)
        echo "Aborting."
        exit 0
        ;;
    esac
    openshell term
    ;;
  *)
    echo "Sandbox '$NAME' exists in state '$phase'."
    read -r -p "Delete and recreate it? [Y/n] " answer
    case "${answer:-Y}" in
      n|N|no|No|NO)
        echo "Aborting."
        exit 0
        ;;
    esac
    openshell sandbox delete "$NAME"
    create_sandbox
    ;;
esac

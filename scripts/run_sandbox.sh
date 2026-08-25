#!/bin/bash
set -euo pipefail

# Inference goes through https://inference.local (gateway-side routing);
# no credential provider is attached to the sandbox on purpose.

NAME="pi-sandbox"

create_sandbox() {
  openshell sandbox create \
    --name "$NAME" \
    --from local-openshell-pi:latest \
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

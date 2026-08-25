#!/usr/bin/env bash
set -euo pipefail
IMAGE=local-openshell-pi:latest
# Registry-style alias of the same image. The gateway's docker driver cannot
# see unqualified local image names (it falls back to a registry pull, which
# fails), so `openshell sandbox create --from` needs a registry-looking
# reference; pi-sandbox defaults to this tag.
ALIAS=pi-sandbox.local/openshell-pi:latest
docker build -t "$IMAGE" -t "$ALIAS" .

#!/bin/bash
# Build the base pi agent image (build context = this agent directory).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
docker build -t pi-openshell-base-agent .

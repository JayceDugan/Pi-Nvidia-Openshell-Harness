#!/bin/bash
# Build every agent image. Thin wrapper kept for muscle memory and the
# agent skills that reference it — the user-facing entry point is `pis build`.
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/pis" build all

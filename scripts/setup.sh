#!/usr/bin/env bash
# One-time (idempotent) setup for this project:
#   1. init the OpenShell submodule
#   2. symlink the relevant OpenShell agent skills into .agents/skills
#   3. sanity-check external tools (openshell CLI, docker, pi)
# Safe to re-run at any time.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SKILLS_DIR=".agents/skills"
SKILLS=(openshell-cli generate-sandbox-policy debug-openshell-cluster debug-inference)

echo "==> OpenShell submodule"
git submodule update --init OpenShell
if [ ! -d OpenShell/.agents/skills ]; then
  echo "ERROR: OpenShell/.agents/skills not found — submodule checkout looks wrong" >&2
  exit 1
fi

echo "==> Agent skills (project .agents/skills -> OpenShell submodule)"
mkdir -p "$SKILLS_DIR"
for skill in "${SKILLS[@]}"; do
  if [ ! -d "OpenShell/.agents/skills/$skill" ]; then
    echo "  ! skipping $skill (not in submodule; upstream layout changed?)"
    continue
  fi
  ln -sfn "../../OpenShell/.agents/skills/$skill" "$SKILLS_DIR/$skill"
  echo "  linked $skill"
done

echo "==> External tools"
for cmd in openshell docker pi git; do
  if command -v "$cmd" >/dev/null 2>&1; then
    echo "  ok: $cmd"
  else
    echo "  ! missing: $cmd (see README for install steps)"
  fi
done

echo "==> Done. Notes:"
echo "  - pi skill lists are scanned at session start: restart pi to see the new skills"
echo "  - gateway install/registration: see README.md"
echo "  - image build: ./build.sh"

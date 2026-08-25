#!/usr/bin/env bash
# One-time (idempotent) setup for this project:
#   1. init the OpenShell submodule
#   2. symlink the relevant OpenShell agent skills into .agents/skills
#   3. sanity-check external tools (openshell CLI, docker, pi)
#   4. optionally install the `pis` command (pi in a fresh sandbox)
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

# Install a `pis` wrapper into a PATH dir so you can just `cd <project> && pis`.
install_pis() {
  local dirs="$HOME/.local/bin"
  local d dest="$HOME/.local/bin" ifsave="$IFS"
  IFS=':'
  for d in $PATH; do dirs="$dirs $d"; done
  IFS="$ifsave"
  for d in $dirs; do
    if [ -n "$d" ] && [ -d "$d" ] && [ -w "$d" ]; then
      dest="$d"
      break
    fi
  done
  mkdir -p "$dest"
  cat > "$dest/pis" <<EOF
#!/usr/bin/env bash
exec "$ROOT/scripts/pi-sandbox" "\$@"
EOF
  chmod +x "$dest/pis"
  echo "  installed $dest/pis"
  case ":$PATH:" in
    *":$dest:"*) ;;
    *) echo "  ! $dest is not on your PATH: add  export PATH=\"\$PATH:$dest\"  to your shell rc" ;;
  esac
}

echo "==> Optional: 'pis' command (run pi in a fresh sandbox for the current project)"
if [ -t 0 ]; then
  read -r -p "Install pis now? [y/N] " ans
  case "$ans" in
    y|Y|yes|YES) install_pis ;;
    *)
      echo "  skipped. To install later: re-run ./scripts/setup.sh and say yes, or"
      echo "  manually: ln -sf "$ROOT/scripts/pi-sandbox" ~/.local/bin/pis"
      ;;
  esac
else
  echo "  skipped (non-interactive). Re-run setup.sh interactively, or manually:"
  echo "  ln -sf "$ROOT/scripts/pi-sandbox" ~/.local/bin/pis"
fi

echo "==> Done. Notes:"
echo "  - pi skill lists are scanned at session start: restart pi to see the new skills"
echo "  - gateway install/registration: see README.md"
echo "  - image build: ./build.sh"

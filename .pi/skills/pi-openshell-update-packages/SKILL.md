---
name: pi-openshell-update-packages
description: Check whether the pinned pi extension packages are up to date and bump the stale ones to latest — resolves npm latest versions, vets lifecycle scripts, updates pins in agents/base/pi-config/settings.json and agents/base/Dockerfile together, then rebuilds the sandbox image. Use when asked whether the pi packages are current, to update or bump pi extension package versions, or to sweep for stale pins.
---

# Pi OpenShell package updates

Bulk or single-package version updates for the pi extensions baked into the
sandbox image. `agents/base/pi-config/settings.json` is the source of truth
for the pin set; the `agents/base/Dockerfile` preinstall block must carry the
same versions exactly.
A drift makes pi fail loudly at startup — the sandbox has no npm egress and
cannot self-heal (see the guardrail in `pi-openshell-manage-packages`).

## Update sweep

1. Read the current pins from `packages` in `agents/base/pi-config/settings.json`
   (`npm:<pkg>@<ver>`). Done when every pinned package and version is listed.
2. Resolve the latest version for each package on the host (it has network;
   the sandbox does not). Done when every package has a latest version:
   ```bash
   for p in <pkgs...>; do npm view "$p" version; done
   ```
3. Report the was → latest table and identify the stale set. If nothing is
   stale, stop here and say so — no edits, no rebuild.
4. Vet each new version before baking it in. Done when every new version has
   no lifecycle script (`preinstall`/`install`/`postinstall`) performing
   network fetches or binary downloads, and no unexpected
   `optionalDependencies`:
   ```bash
   npm view <pkg>@<latest> scripts optionalDependencies
   ```
   A big version jump (e.g. 0.3 → 0.5) earns a changelog skim — flag it to
   the user rather than deciding for them.
5. Bump the stale pins in **both** files to the vetted versions:
   `agents/base/pi-config/settings.json` (`npm:<pkg>@<ver>`) and the
   `agents/base/Dockerfile` preinstall block (`<pkg>@<ver>`). Done when the
   two pin sets agree exactly:
   ```bash
   grep -o 'npm:[a-z-]*@[0-9.]*' agents/base/pi-config/settings.json
   grep -o 'pi-[a-z-]*@[0-9.]*' agents/base/Dockerfile
   ```
6. Rebuild and recreate the sandbox:
   ```bash
   ./build.sh
   ./scripts/run_sandbox.sh
   ```
7. Verify inside the sandbox. Done when each updated package's baked
   `package.json` reports the new version and pi starts cleanly:
   ```bash
   node -p "require('/sandbox/.pi/agent/npm/node_modules/<pkg>/package.json').version"
   pi --list-models
   ```

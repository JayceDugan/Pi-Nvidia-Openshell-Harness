---
name: pi-openshell-manage-packages
description: Add or remove pi npm extension packages for the OpenShell sandbox image in this repo. Use when asked to add a pi package/extension to the sandbox, remove one, or when pi fails at sandbox startup with npm 403 / policy_denied from registry.npmjs.org. Version updates and freshness sweeps are handled by pi-openshell-update-packages.
---

# Pi OpenShell package management

pi extension packages ship baked into the sandbox image with pinned versions —
the sandbox gets zero npm egress (`agents/base/policy.yaml` grants no registry
host). A package is fully in place only when its pinned version appears in
**both** files, exactly matching:

- `agents/base/pi-config/settings.json` → `"npm:<pkg>@<ver>"` in `packages`
- `agents/base/Dockerfile` → `<pkg>@<ver>` in the preinstall `RUN npm install` block

Why pins are mandatory: pi's startup check skips install when
`<agentDir>/npm/node_modules/<pkg>` satisfies the spec, and a *pinned* spec
also skips the `npm view` update probe entirely. With no registry access the
sandbox cannot self-heal — so if the two files disagree, pi fails loudly at
startup instead of silently running the wrong version.

## Guardrail

`agents/base/policy.yaml` must never gain registry.npmjs.org (or any npm
registry host)
to make a package work — that would let the sandboxed agent fetch and run
arbitrary packages. An npm `403 policy_denied` at pi startup means a pin is
missing or drifted: fix the image build / pins per the steps below. The
`NOTE` in `policy.yaml` carries the same rule.

## Add a package

1. Resolve the latest version on the host (it has network; the sandbox does
   not). Done when a concrete version is in hand:
   ```bash
   npm view <pkg> version
   ```
2. Vet the package before baking it in. Done when lifecycle scripts are
   confirmed free of network fetches / binary downloads:
   ```bash
   npm view <pkg> scripts dist.tarball
   ```
   If a `preinstall`/`install`/`postinstall` script downloads something at
   runtime, stop and tell the user which host that needs — that host may
   deserve its own narrow policy entry.
3. Add `"npm:<pkg>@<version>"` to `packages` in `agents/base/pi-config/settings.json`.
4. Add `<pkg>@<version>` to the `agents/base/Dockerfile` preinstall block, same version.
5. Rebuild and recreate the sandbox:
   ```bash
   ./build.sh
   ./scripts/run_sandbox.sh
   ```
6. Verify inside the sandbox. Done when the package directory exists and pi
   starts with no npm install attempts or 403s:
   ```bash
   ls /sandbox/.pi/agent/npm/node_modules/<pkg>
   pi --list-models
   ```

## Update a package

Version bumps — single or bulk, "are we up to date?" sweeps — belong to the
`pi-openshell-update-packages` skill; use it instead of improvising.

## Remove a package

Remove the entry from both files, rebuild, recreate, and verify pi starts
clean with the package gone from `/sandbox/.pi/agent/npm/node_modules/`.

## Notes

- The host-side `~/.pi/agent/settings.json` (macOS) is separate from
  `agents/base/pi-config/`; the host has network and needs no pins.
- If a package pulls native optional deps (per-platform binaries), build and
  run the image on the same architecture so npm resolves the right binaries
  at build time.
- A package whose runtime feature downloads a binary later (e.g. a managed
  browser) is a different case: that download's host is not covered by this
  skill and needs its own decision.

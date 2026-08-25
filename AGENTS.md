# OpenShell Pi Harness

Runs the pi coding agent inside NVIDIA OpenShell sandboxes (local gateway,
custom image, egress-restricted). See README.md for the workflow.

## OpenShell docs and CLI first

Before implementing or changing anything OpenShell-facing — sandbox lifecycle
(create/connect/exec/upload/download), `policy.yaml`, providers, gateway
settings, or any `openshell` flag — verify the intended behavior against the
authoritative sources first:

1. Official docs: https://docs.nvidia.com/openshell/ — tutorials at
   `/openshell/get-started/tutorials/` (e.g. provider credential refresh:
   `microsoft-graph-provider-refresh`).
2. The installed CLI: `openshell <command> --help` — flag names, subcommand
   shapes, and option conflicts (e.g. `--upload` vs `-- <COMMAND>`) come from
   the local install, which may lag or lead the docs.

The scripts in this repo are usage examples, not a spec: when in doubt, re-derive
flags from `--help` rather than copying them.

## Gotchas

- `policy.yaml` and `pi-config/` are baked into the image (see Dockerfile).
  After editing either, rebuild with `./build.sh` before the change is live.
  The gateway's docker driver can't see unqualified local image names
  (`sandbox create` falls back to a registry pull and fails), so `build.sh`
  tags the image both `local-openshell-pi:latest` and
  `pi-sandbox.local/openshell-pi:latest`; sandbox scripts use the alias.
- The browser's TLS is blanket-trusted (`ignoreHttpsErrors` in
  `/sandbox/.agent-browser/config.json`) because the gateway proxy MITM-TLS
  and the runtime CA can't be baked into the image. When the agent-browser
  pin is bumped, switch to `caCert: /etc/openshell-tls/ca-bundle.pem`.
- pi extensions are pinned and pre-installed at `/sandbox/.pi/agent/npm/`.
  Version pins live in both `pi-config/settings.json` and the Dockerfile;
  bump both together. Never whitelist `registry.npmjs.org` egress to fix an
  install problem — fix the pins instead.
- Sandbox names are limited to 19 characters.
- `sandbox create --upload` cannot be combined with `-- <COMMAND>`; create
  with `--detach -- sleep infinity` and `sandbox upload` separately.
- The uploader skips `.git`; upload it explicitly for git work: `sandbox
  upload <name> <proj>/.git /sandbox/<proj>`.
- The agent's web browser (vercel-labs `agent-browser` + Playwright Chromium,
  both baked into the image) may only reach hosts in the `browser:` policy in
  `policy.yaml` — a per-host whitelist. Missing images/fonts/APIs on a rendered
  page are missing whitelist entries, not a bug. Add hosts there and rebuild
  (or `openshell sandbox ...` policy update), not the image pins.
- Git push from the sandbox uses the real token via `--env GITHUB_TOKEN` + a
  credential helper (see README "Why the push token is a real env var"): the
  provider v2 proxy rewrites placeholders in Bearer/paths/queries but not in
  Basic auth, and GitHub's git endpoints reject Bearer. Do not "fix" this by
  putting the token in the sandbox's git config or remote URL.

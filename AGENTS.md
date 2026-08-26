# OpenShell Pi Harness

Runs the pi coding agent inside NVIDIA OpenShell sandboxes (local gateway,
locally built agent images, egress-restricted). Each directory under
`agents/` is one agent type with its own Dockerfile, `policy.yaml`,
`pi-config/`, and `agent.json` manifest; `agents/base` is the reference pi
agent (see `agents/base/README.md`). **`pis` (repo root) is the single entry
point** for all harness operations — `pis --help` documents every
subcommand; the one-shot scripts were retired into it. See README.md for the
workflow and `docs/troubleshooting.md` for failure modes.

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

- All harness operations go through `./pis` (setup, doctor, smoke, build,
  run, list/connect/delete, prune, scratch, agent list, provider create,
  inference set, profile list/apply). The old one-shot scripts
  (`scripts/setup.sh`, `scripts/pi-sandbox`, etc.) are retired — do not
  reintroduce parallel scripts; extend `pis`.
- `pis` changes must keep the quality rails green: `bash tests/run.sh`
  (stub-based; tests never touch the real gateway — external commands are
  replaced by the stubs in `tests/fixtures/stubs/`), `shellcheck -S warning`,
  and `bash scripts/pin-drift.sh` (CI enforces all three). Add/extend the
  matching `tests/test-<area>.sh` before changing `pis` behavior.
- `pis` config: env > `<repo>/.pis/config.env` > `~/.config/pis/config.env`
  > defaults (`PIS_*` keys; `pis --help` lists them). `pis doctor` prints the
  effective config on its first line.
- When a new failure mode is confirmed, add its symptom → cause → fix to
  `docs/troubleshooting.md`.
- `policy.yaml` and `pi-config/` live in the agent dir (`agents/base/`) and
  are baked into the image (see its Dockerfile). After editing either,
  rebuild (`./pis build base`) before the change is live.
- pi extensions are pinned and pre-installed at `/sandbox/.pi/agent/npm/`.
  Version pins live in both `agents/base/pi-config/settings.json` and
  `agents/base/Dockerfile`; bump both together. Never whitelist `registry.npmjs.org` egress to fix an
  install problem — fix the pins instead.
- Sandbox names are limited to 19 characters.
- `sandbox create --upload` cannot be combined with `-- <COMMAND>`; create
  with `--detach -- sleep infinity` and `sandbox upload` separately.
- The uploader skips `.git`; upload it explicitly for git work: `sandbox
  upload <name> <proj>/.git /sandbox/<proj>`.
- Git push from the sandbox uses the real token via `--env GITHUB_TOKEN` + a
  credential helper (see README "Why the push token is a real env var"): the
  provider v2 proxy rewrites placeholders in Bearer/paths/queries but not in
  Basic auth, and GitHub's git endpoints reject Bearer. Do not "fix" this by
  putting the token in the sandbox's git config or remote URL.

## Agent skills

### Issue tracker

Issues and specs live as GitHub issues on `JayceDugan/Pi-Nvidia-Openshell-Harness` (via the `gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

Default five-role vocabulary; each label string equals its role name. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `CONTEXT.md` at the repo root, ADRs in `docs/adr/`. See `docs/agents/domain.md`.

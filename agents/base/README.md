# agents/base — base pi agent

The reference agent for this repo: the [pi coding agent](https://github.com/badlogic/pi-mono)
running inside an OpenShell sandbox with egress restricted to local inference.

Each directory under `agents/` is one agent **type** — a self-contained
directory holding everything needed to build its image:

```
agents/base/
  Dockerfile     # image build (context = this directory); pi pinned here
  build.sh       # docker build -t pi-openshell-base-agent .
  policy.yaml    # sandbox egress/filesystem policy, baked into the image
  agent.json     # manifest: name, image tag, default model, description
  pi-config/     # baked into the image at /sandbox/.pi/agent/
    models.json      # registers the https://inference.local provider
    settings.json    # default model + pinned pi npm extension packages
```

The `agent.json` manifest is what the CLI drives off (`pis build`,
`pis run --agent`, `pis agent list`). The image tag must be
`pi-openshell-<name>-agent:latest` — `pis` validates the convention and
rejects a broken manifest rather than guessing.

## Build

```bash
cd <repo-root> && ./pis build base     # one agent
cd <repo-root> && ./pis build all      # every agent under agents/
```

The image is tagged `pi-openshell-base-agent:latest`.

## Run

```bash
# Minimal — a shell in the agent:
openshell sandbox create --from pi-openshell-base-agent:latest -- bash -lc 'pi'

# Or the git round-trip workflow from anywhere:
cd <project> && pis              # fresh sandbox, pi inside, auto-cleanup
cd <project> && pis --agent <name>   # pick a different agent type
```

Inference goes through `https://inference.local` (gateway-side routing,
no API keys in the sandbox); see the root README for the gateway setup.

## Creating a new agent type

1. `cp -r agents/base agents/<name>` and edit freely — the whole directory
   is the build context, so nothing else in the repo needs to change.
   Typical changes:
   - `agent.json` — the manifest: `name` (must equal the directory name),
     `image` (must be `pi-openshell-<name>-agent:latest`), `default_model`,
     `description`.
   - `Dockerfile` — install the agent (or a different version of pi),
     add tools, adjust the preinstalled npm extension pins (the pins must
     match `pi-config/settings.json` **exactly** — a mismatch makes pi
     fail loudly at startup; see `.pi/skills/pi-openshell-manage-packages`),
     and tag the image with the convention in `build.sh`.
   - `policy.yaml` — the egress policy for the agent. Never add
     `registry.npmjs.org` (or any npm registry host) to work around a
     package problem — fix the pins instead.
   - `pi-config/` — model registration, default model, thinking defaults,
     package pins. The model is configured here, explicitly: whatever model
     id this pi-config declares is what pi uses in this agent's sandboxes.
2. `pis agent list` (validates the manifest) and `pis build <name>`.
3. Spin it up: `cd <project> && pis --agent <name>` or
   `openshell sandbox create --from pi-openshell-<name>-agent:latest ...`

## Gotchas

- After editing `policy.yaml` or `pi-config/`, rebuild before the change is
  live (both are baked into the image at build time).
- The sandbox never reaches `registry.npmjs.org`: pi's extension packages are
  pre-installed at `/sandbox/.pi/agent/npm/` at image build time and pi finds
  them at startup. If pi fails at startup with `npm 403 policy_denied`, a pin
  is missing or drifted between `pi-config/settings.json` and the `Dockerfile`
  — the repo skills `pi-openshell-manage-packages` and
  `pi-openshell-update-packages` handle that; `pis doctor` catches the drift.

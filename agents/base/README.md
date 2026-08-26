# agents/base — base pi agent

The reference agent for this repo: the [pi coding agent](https://github.com/badlogic/pi-mono)
running inside an OpenShell sandbox with egress restricted to local inference.

Each directory under `agents/` is one agent **type** — a self-contained
directory holding everything needed to build its image:

```
agents/base/
  Dockerfile     # image build (context = this directory)
  build.sh       # docker build -t pi-openshell-base-agent .
  policy.yaml    # sandbox egress/filesystem policy, baked into the image
  pi-config/     # baked into the image at /sandbox/.pi/agent/
    models.json      # registers the https://inference.local provider
    settings.json    # default model + pinned pi npm extension packages
```

## Build

```bash
./build.sh                 # from this directory
# or from the repo root (builds every agent under agents/):
cd <repo-root> && ./build.sh
```

The image is tagged `pi-openshell-base-agent:latest`.

## Run

```bash
# Minimal — a shell in the agent:
openshell sandbox create --from pi-openshell-base-agent -- bash -lc 'pi'

# Or the git round-trip workflow from the repo root:
cd <project> && pis             # fresh sandbox, pi inside, auto-cleanup
```

Inference goes through `https://inference.local` (gateway-side routing,
no API keys in the sandbox); see the root README for the gateway setup.

## Creating a new agent type

1. `cp -r agents/base agents/<name>` and edit freely — the whole directory
   is the build context, so nothing else in the repo needs to change.
   Typical changes:
   - `Dockerfile` — install the agent (or a different version of pi),
     add tools, adjust the preinstalled npm extension pins (the pins must
     match `pi-config/settings.json` **exactly** — a mismatch makes pi
     fail loudly at startup; see `.pi/skills/pi-openshell-manage-packages`).
   - `policy.yaml` — the egress policy for the agent. Never add
     `registry.npmjs.org` (or any npm registry host) to work around a
     package problem — fix the pins instead.
   - `pi-config/` — model, thinking defaults, package pins.
2. Tag the image with a name that identifies the type, e.g.
   `docker build -t pi-openshell-<type>-agent .` (edit `build.sh` to match).
   The root `./build.sh` picks it up automatically.
3. Spin it up: `openshell sandbox create --from pi-openshell-<type>-agent ...`

## Gotchas

- After editing `policy.yaml` or `pi-config/`, rebuild before the change is
  live (both are baked into the image at build time).
- The sandbox never reaches `registry.npmjs.org`: pi's extension packages are
  pre-installed at `/sandbox/.pi/agent/npm/` at image build time and pi finds
  them at startup. If pi fails at startup with `npm 403 policy_denied`, a pin
  is missing or drifted between `pi-config/settings.json` and the `Dockerfile`
  — the repo skills `pi-openshell-manage-packages` and
  `pi-openshell-update-packages` handle that.

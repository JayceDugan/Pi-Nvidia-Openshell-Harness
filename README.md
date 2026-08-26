# Pi harness for NVIDIA OpenShell

Turn-key pi agent harness: the [pi](https://pi.dev) coding agent runs inside
egress-restricted OpenShell sandboxes, fully under local control — a local
gateway, locally built agent images, and inference routed through
`https://inference.local` (no API keys in the sandbox).

One command covers the whole harness: **`pis`** (at the repo root). Everything
else in this repo exists to make `pis` work.

## Quickstart

```bash
git clone <this-repo> && cd pi-harness-nvidia-openshell
./pis setup          # guided, idempotent — safe to re-run any time
./pis                # from inside any project: fresh sandbox + pi
git pull             # collect the agent's commits
```

`pis setup` installs the `pis` wrapper into your PATH (`~/.local/bin`),
registers the local gateway, creates the inference provider and route,
imports the git-push credential profile, builds the agent image, and runs a
real end-to-end smoke test. `--yes` skips the prompts.

Verify any time: `./pis doctor` (checks every moving part and prints the exact
fix for each failure; non-zero exit on failure) and `./pis smoke` (throws away
a real sandbox, asks the model one word).

## Day-to-day

```bash
cd <project> && pis                    # fresh sandbox for this project (run)
cd <project> && git pull               # the agent committed/pushed in the sandbox
./pis build all                        # after agent image/policy changes
./pis list                             # sandboxes
./pis connect <name>                   # attach to a kept sandbox
./pis delete <name>                    # discard a sandbox
./pis prune --dry-run                  # find Error-phase sandboxes (then without the flag)
./pis scratch [dir]                    # persistent scratch sandbox (no git round-trip)
```

`pis run` (the default subcommand): creates a one-shot sandbox with an
auto-generated name, uploads the project **including `.git`** (the uploader
skips `.git`, so it gets a second explicit upload), rewrites an SSH origin to
HTTPS *in the sandbox copy only*, preconfigures a git credential helper using
your host `gh` login token (injected with `--env GITHUB_TOKEN`), and runs `pi`
at `/sandbox/<project>`. On clean pi exit the sandbox is deleted; on abnormal
exit (crash, Ctrl-C) it is kept and `pis connect <name>` continues it.

## `pis` subcommands

| Command | What it does |
| --- | --- |
| `setup [--yes]` | Guided, idempotent first-time setup (tools, gateway, provider, inference routing, git-push profile, images, smoke) |
| `doctor` | Check every moving part; exit non-zero on failure, each failure with its fix |
| `smoke` | Real end-to-end round-trip (throwaway sandbox, one-word model answer) |
| `build [name\|all]` | Build agent images (manifest-driven; default `all`) |
| `run [--agent N] [dir]` | Fresh sandbox + git round-trip for a project (default when a dir is given or no args) |
| `list` / `connect <name>` / `delete <name>` | Sandbox lifecycle passthroughs |
| `prune [--dry-run]` | Delete sandboxes stuck in the `Error` phase |
| `scratch [dir]` | Persistent named scratch sandbox for non-git work |
| `agent list` | List agent types under `agents/` (manifest-driven) |
| `provider create [--url <ep>] [--model <m>]` | Create/refresh the OpenAI-compatible provider for the model endpoint |
| `inference set [--provider <p>] [--model <m>] [--timeout <s>]` | Route `https://inference.local` (hot-reloads in ~5s) |
| `profile list\|apply <name>` | Lint/import/instantiate a gateway provider profile |
| `tools-check` | Check external tools against `tools.conf` (used by CI) |

## Configuration

Precedence: **env > repo-local > machine > built-in defaults**.

| Key | Default | Meaning |
| --- | --- | --- |
| `PIS_GATEWAY_URL` | `https://localhost:17670` | Local gateway endpoint |
| `PIS_INFERENCE_PROVIDER` | `devbox-vllm` | Gateway provider the route points at |
| `PIS_INFERENCE_MODEL` | *(none)* | Model id the route rewrites to (`pis inference set`) |
| `PIS_MODEL_ENDPOINT` | `auto` (probes localhost 8000/11434/30000) | Model server the provider calls |
| `PIS_INFERENCE_TIMEOUT` | `300` | Route timeout in seconds (long generations) |
| `PIS_DEFAULT_AGENT` | `base` | Agent type for `build`/`run`/`smoke` |

Files: machine config `~/.config/pis/config.env`, repo-local
`<repo>/.pis/config.env` (git-ignore it). Env overrides are the same names
without the file. `pis setup` writes what it learns into the machine config,
so later commands work from a fresh shell.

## Inference routing (`https://inference.local`)

Inside the sandbox, `https://inference.local` is the **only** inference path:
- HTTPS-only, credentials injected by the gateway (no API keys in the sandbox)
- The router strips caller `Authorization` and rewrites `model` to the
  configured one
- OpenAI-compatible patterns only: `/v1/chat/completions`, `/v1/completions`,
  `/v1/responses`, `/v1/embeddings`, `/v1/models`

Pi is preconfigured via `agents/base/pi-config/` (baked into the image at
`/sandbox/.pi/agent/`):
- `models.json` registers provider `openshell` at `https://inference.local/v1`
  (openai-completions, placeholder apiKey, Qwen3.8-27B with
  qwen-chat-template thinking)
- `settings.json` sets it as the default model, so bare `pi` works
- The npm extension packages listed in `settings.json` are **pinned** and
  pre-installed into `/sandbox/.pi/agent/npm/` at image build time
  (`agents/base/Dockerfile`). pi finds them at startup and never needs
  `registry.npmjs.org` egress — the sandbox policy grants it none. To update a
  package, bump the pin in `settings.json` **and** the Dockerfile together,
  then rebuild. CI catches drift (`scripts/pin-drift.sh`).

## Adding an agent type

Each directory under `agents/` is one agent type: its own `Dockerfile`,
`build.sh`, `policy.yaml`, `pi-config/`, and an `agent.json` manifest (name,
image, default model, description). `pis build`, `pis run --agent`, and
`pis agent list` are driven by the manifests — the image tag must be
`pi-openshell-<name>-agent:latest` (validated, not guessed). Adding a type is
copy + edit with no other repo changes:

1. `cp -r agents/base agents/<name>` and edit:
   - `agent.json` — the manifest (`name` must equal the directory name).
   - `Dockerfile` — the agent install, tools, npm extension pins (must match
     `pi-config/settings.json` exactly — drift makes pi fail loudly at
     startup), image tag.
   - `policy.yaml` — the egress policy (never add `registry.npmjs.org` to
     work around a package problem — fix the pins instead).
   - `pi-config/` — model registration, default model, thinking defaults,
     package pins. The model is configured per agent here, explicitly: the
     model id this pi-config declares is what pi uses in this agent's
     sandboxes. Changing it means editing the pi-config and rebuilding.
2. `pis agent list` (validates the manifest) and `pis build <name>`.
3. `cd <project> && pis --agent <name>`.

See [`agents/base/README.md`](agents/base/README.md) for the reference agent
and its gotchas.

## Providers & local models

Any OpenAI-compatible local model server works; `pis provider create`
points the gateway at it and `pis inference set` routes
`https://inference.local` to the model you want.

- **vLLM** (default): `vllm serve <model> --port 8000` →
  `./pis provider create --url http://<host>:8000/v1 --model <model-id>`
- **Ollama**: `ollama serve` (port 11434, OpenAI-compatible at `/v1`) →
  `./pis provider create --url http://<host>:11434/v1 --model <model-id>`
- **sglang**: `python -m sglang.launch_server --port 30000` →
  `./pis provider create --url http://<host>:30000/v1 --model <model-id>`

Long generations: `./pis inference set --timeout 600`. Switching models:
`./pis inference set --model <model-id>` (hot-reloads in ~5s). After any of
this: `./pis smoke` to prove the chain end to end. (Model ids with a provider
prefix like `unsloth/...` are what the gateway route rewrites to; the agent's
pi-config declares the same id with the `openshell/` provider prefix.)

## Repo layout

```
pis                  the CLI (bash; this file is the spec for its commands)
build.sh             thin wrapper: ./pis build all
agents/              one directory per agent type — see agents/base/README.md
tools.conf           minimum external tool versions (pis tools-check, CI)
scripts/pin-drift.sh package pin drift check (pis doctor, CI)
provider-profiles/   gateway-side credential provider profiles (git push)
tests/               stub-based test suite for pis (tests/run.sh)
.github/workflows/   CI: shellcheck + pin drift + test suite
docs/                troubleshooting + agent workflow docs
OpenShell/           the OpenShell source (git submodule: gateway + CLI)
```

## Troubleshooting

Start with `./pis doctor` — every check prints the exact fix. Manual
troubleshooting, error-message → cause → fix:
[`docs/troubleshooting.md`](docs/troubleshooting.md).

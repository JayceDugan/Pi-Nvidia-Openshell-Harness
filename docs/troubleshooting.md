# Troubleshooting

Start with `./pis doctor` — it checks every moving part and prints the exact
fix under each failure. This page is the manual fallback: symptom → cause →
fix.

## Gateway

**`pis doctor`: `[FAIL] gateway … is not registered` / gateway unreachable**
Cause: the local gateway service isn't running or the CLI doesn't know it.
Fix:

```bash
brew services restart openshell
openshell gateway add https://localhost:17670 --local --name openshell
```

**Gateway is up but slow to come back after a restart**
The CLI caches the registration; re-run `pis doctor` (or `pis setup`, which
does the restart + add dance for you).

## Inference / model

**`pis smoke`: FAIL / `[FAIL] model endpoint not answering`**
Cause: the model server (vLLM/Ollama/sglang) isn't running where
`PIS_MODEL_ENDPOINT` points. Fix:

```bash
# from the machine running the model server
curl -s http://127.0.0.1:8000/v1/models    # vLLM default port

# then make sure provider + route match reality:
pis provider create --url http://<host>:8000/v1 --model <model-id>
pis smoke
```

**`inference.local` answers but with the wrong model / model rewrite errors**
The gateway route rewrites `model` to the configured one. Fix:
`pis inference set --model <model-id>` (hot-reloads in ~5s). `pis doctor`
warns when the agent's pi-side default model and the gateway route disagree.

**Inference times out on long generations**
Raise the route timeout: `pis inference set --timeout 600`.

**pi in the sandbox: `failed to verify inference endpoint` / no `openshell`
model in `pi --list-models`**
Inside a sandbox, verify the path by hand:

```bash
curl https://inference.local/v1/chat/completions -H 'Content-Type: application/json' \
  -d '{"messages":[{"role":"user","content":"hi"}],"max_tokens":16}'
pi --list-models | grep openshell
```

If curl fails inside the sandbox but `pis smoke` passes on the host, the
sandbox image is stale — `pis build all` and retry. See also the
`debug-inference` skill (linked into `.agents/skills/` by `pis setup`).

**pi starts but errors with npm `403` / `policy_denied` from
`registry.npmjs.org`**
Pin drift between `agents/base/pi-config/settings.json` and
`agents/base/Dockerfile`: pi can't reach the registry (policy), so a package
pi expects isn't baked in. Fix: bump the pin in both files together, then
`pis build base && pis smoke`. (See the `pi-openshell-manage-packages` /
`pi-openshell-update-packages` skills.)

## Git / push

**Push from the sandbox: `Authentication failed` / `could not read Username`**
Cause: `pis run` injects the token from your host `gh` login. Check
`gh auth status` on the host; if not logged in: `gh auth login`.

**Push works but `git` hangs**
The sandbox has no egress to port 22 — SSH remotes can't be pushed from the
sandbox. `pis run` rewrites an SSH origin to HTTPS automatically in the
sandbox copy; if you created the sandbox by hand, `git remote set-url origin
https://github.com/<org>/<repo>.git` inside it.

**`api.github.com` calls from the sandbox get 401/403**
The `gh`/REST path uses the `github-push` provider (gateway-held token).
Refresh: `pis profile apply github-push` (re-imports the profile and updates
the provider credential from `gh auth token`).

**Push is rejected: token permission**
The token in your `gh` login needs the repo's `Contents` (write) scope; re-do
`gh auth login` with repo scope.

### Why the push token is a real env var, not a provider placeholder

The clean OpenShell mechanism (provider v2: gateway holds the secret, the
sandbox gets a placeholder, the proxy rewrites it) works for `gh`/API traffic
— see `provider-profiles/github-push.yaml` (imported profile + `github-push`
provider instance; placeholder resolution verified against `api.github.com`).
But the proxy only rewrites placeholders in Bearer headers, URL paths, and
queries — not inside base64-decoded Basic auth. Git over HTTPS can only
authenticate via Basic, and GitHub's git endpoints reject
`Authorization: Bearer`. So `git` pushes with the real token from `--env`;
the egress policy still confines it (only `git`/`gh` may reach GitHub hosts).
If the proxy ever rewrites Basic auth, the provider path becomes fully
secret-free — this gap is worth an issue upstream.

## Sandboxes

**`sandbox list` shows phase `Error`**
The main process exited (e.g. Ctrl-C in the sandbox shell). The sandbox is
stuck, not your fault. Fix: `pis prune --dry-run` then `pis prune` (or
`pis delete <name>` for one). For long-lived work keep the main process alive
with `-- sleep infinity` (what `pis run` and `pis scratch` do).

**`sandbox create: name too long`**
Sandbox names are limited to 19 characters. `pis` generates short
slug+counter names automatically; keep manual names under the limit.

**Uploads skip files**
The uploader skips `.git` (fix: a second explicit
`openshell sandbox upload <name> <proj>/.git /sandbox/<proj>` — `pis run` does
this) and respects `.gitignore`. `openshell sandbox download <name> <path>
<dest>` extracts contents directly into `<dest>`.

**Model thinks when you didn't ask / doesn't think when you did**
Qwen thinking models served by vLLM think by default; pi maps its thinking
level to `chat_template_kwargs.enable_thinking` (off by default).
`pi --thinking high` opts in.

## `pis` itself

**`pis` not found on PATH**
Re-run `./pis setup` (it installs the wrapper, preferring `~/.local/bin`).
Manual: `ln -sf <repo>/pis ~/.local/bin/pis`.

**Stale config**
Machine config lives at `~/.config/pis/config.env` (override with
`PIS_CONFIG_FILE`); repo-local at `<repo>/.pis/config.env`
(`PIS_REPO_CONFIG_FILE`). Env vars win over both. Delete a line (or `env
PIS_…=` for one command) to reset a key to its default. `pis doctor` prints
the effective config on its first line.

**Tests / CI**
The stub suite never touches the real gateway: `bash tests/run.sh`. CI runs
shellcheck, `scripts/pin-drift.sh`, and the suite (`.github/workflows/ci.yml`).

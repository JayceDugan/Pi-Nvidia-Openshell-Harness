# Nvidia Openshell Install

Start or restart the local gateway with:
  brew services restart openshell

Register it with the OpenShell CLI:
  openshell gateway add https://localhost:17670 --local --name openshell

## For systemd service
To start nvidia/openshell/openshell now and restart at login:
  brew services start nvidia/openshell/openshell

## For one time start:
Or, if you don't want/need a background service you can just run:
  /opt/homebrew/opt/openshell/libexec/openshell-gateway-homebrew-service
openshell: restarting OpenShell Homebrew service...

On Success: 

==> Successfully started `openshell` (label: homebrew.mxcl.openshell)
openshell: registering local gateway as jayce...
✓ Gateway 'openshell' added and set as active
  Endpoint: https://localhost:17670
  Type: local
✓ TLS certificates present

# Inference routing (https://inference.local)

Gateway-side (run once on the host):

```bash
./scripts/create_vllm_provider.sh          # openai-compatible provider -> devbox vLLM
./scripts/set_vllm_provider_for_inference.sh  # route inference.local to it
openshell inference update --timeout 300   # long generations; hot-reloads in ~5s
```

Inside the sandbox, `https://inference.local` is the only inference path:
- HTTPS-only, credentials injected by the gateway (no API keys in the sandbox)
- The router strips caller `Authorization` and rewrites `model` to the configured one
- OpenAI-compatible patterns only: /v1/chat/completions, /v1/completions, /v1/responses, /v1/embeddings, /v1/models

Pi is preconfigured via `pi-config/` (baked into the image at `/sandbox/.pi/agent/`):
- `models.json` registers provider `openshell` at `https://inference.local/v1`
  (openai-completions, placeholder apiKey, Qwen3.8-27B with qwen-chat-template thinking)
- `settings.json` sets it as the default model, so bare `pi` works
- The npm extension packages listed in `settings.json` are **pinned** and
  pre-installed into `/sandbox/.pi/agent/npm/` at image build time (Dockerfile).
  pi finds them at startup and never needs `registry.npmjs.org` egress — the
  sandbox policy grants it none. To update a package, bump the pin in
  `pi-config/settings.json` **and** the `Dockerfile` together, then rebuild.

```bash
./scripts/build.sh
./scripts/run_sandbox.sh                    # or: openshell sandbox create --name pi-sandbox --from local-openshell-pi:latest -- sleep infinity
openshell sandbox connect pi-sandbox        # interactive pi inside
```

Verify inside a sandbox:

```bash
curl https://inference.local/v1/chat/completions -H 'Content-Type: application/json' \
  -d '{"messages":[{"role":"user","content":"hi"}],"max_tokens":16}'
pi --list-models | grep openshell
pi -p "Reply with exactly one word: hi"
```

Notes:
- A Qwen thinking model served by vLLM thinks by default; pi maps its thinking
  level to `chat_template_kwargs.enable_thinking` (off by default). `pi --thinking high` to opt in.
- `openshell sandbox list` shows phase `Error` when the main process exits (e.g.
  Ctrl-C in the shell). The sandbox is kept by default; use `openshell sandbox
  start`, recreate, or `-- sleep infinity` as the main process.

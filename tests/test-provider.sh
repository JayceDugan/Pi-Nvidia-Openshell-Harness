#!/usr/bin/env bash
# provider / inference / profile subcommands: correct external invocations
# and config persistence.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

test_provider_create() {
  local out rc
  out="$(bash "$PIS" provider create --url http://box:8000/v1 --model m/1 2>&1)"; rc=$?
  assert_exit "$rc" 0 "provider create exits 0"
  assert_call "provider create --name devbox-vllm --type openai --credential OPEN_AI_API_KEY=none --config OPENAI_BASE_URL=http://box:8000/v1" "openai provider created with endpoint"
  assert_call "inference set --provider devbox-vllm --model m/1 --timeout 300" "--model routes inference"
  grep -q '^PIS_MODEL_ENDPOINT=http://box:8000/v1$' "$PIS_STUB_DIR/machine.config" \
    && pass "endpoint persisted" || fail "endpoint not persisted"
  grep -q '^PIS_INFERENCE_MODEL=m/1$' "$PIS_STUB_DIR/machine.config" \
    && pass "model persisted" || fail "model not persisted"
}

test_provider_create_existing_updates() {
  touch "$PIS_STUB_DIR/provider.devbox-vllm"
  local out rc
  out="$(bash "$PIS" provider create --url http://box:8000/v1 2>&1)"; rc=$?
  assert_exit "$rc" 0 "exits 0 when the provider exists"
  assert_no_call "provider create" "not re-created"
  assert_call "provider update devbox-vllm --credential OPEN_AI_API_KEY=none --config OPENAI_BASE_URL=http://box:8000/v1" "refreshed instead"
  assert_contains "$out" "Routing not set" "without --model, routing stays untouched"
}

test_inference_set() {
  local out rc
  out="$(bash "$PIS" inference set --provider p2 --model m/2 --timeout 42 2>&1)"; rc=$?
  assert_exit "$rc" 0 "inference set exits 0"
  assert_call "inference set --provider p2 --model m/2 --timeout 42" "correct external invocation"
  grep -q '^PIS_INFERENCE_PROVIDER=p2$' "$PIS_STUB_DIR/machine.config" \
    && pass "provider persisted" || fail "provider not persisted"
  grep -q '^PIS_INFERENCE_MODEL=m/2$' "$PIS_STUB_DIR/machine.config" \
    && pass "model persisted" || fail "model not persisted"
}

test_inference_set_requires_model() {
  local out rc
  out="$(bash "$PIS" inference set --provider p2 2>&1)"; rc=$?
  assert_exit "$rc" 1 "missing model rejected"
  assert_contains "$out" "no model" "error names the missing flag"
}

test_profile_list() {
  local out rc
  out="$(bash "$PIS" profile list 2>&1)"; rc=$?
  assert_exit "$rc" 0 "profile list exits 0"
  assert_contains "$out" "github-push" "local profile listed"
}

test_profile_apply() {
  local out rc
  out="$(bash "$PIS" profile apply github-push 2>&1)"; rc=$?
  assert_exit "$rc" 0 "profile apply exits 0"
  assert_call "provider profile lint -f $REPO/provider-profiles/github-push.yaml" "linted"
  assert_call "provider profile import -f $REPO/provider-profiles/github-push.yaml" "imported"
  assert_call "provider create --name github-push --type github-push --credential GITHUB_TOKEN=gh-token-123" "instantiated with the gh token"
}

test_profile_apply_reused_provider_updates() {
  touch "$PIS_STUB_DIR/provider.github-push"
  local out rc
  out="$(bash "$PIS" profile apply github-push 2>&1)"; rc=$?
  assert_exit "$rc" 0 "exits 0 when the provider exists"
  assert_no_call "provider create --name github-push" "not re-created"
  assert_call "provider update github-push --credential GITHUB_TOKEN=gh-token-123" "credential refreshed"
}

test_profile_apply_missing() {
  local out rc
  out="$(bash "$PIS" profile apply nope 2>&1)"; rc=$?
  assert_exit "$rc" 1 "unknown profile rejected"
  assert_contains "$out" "no such profile" "error names the profile"
}

run_tests

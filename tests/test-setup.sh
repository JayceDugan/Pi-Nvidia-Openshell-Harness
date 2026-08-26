#!/usr/bin/env bash
# `pis setup`: --yes full chain, idempotency across a second run.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

seed_happy_stubs() {
  # Model matching agents/base so the divergence check stays quiet.
  echo "PIS_INFERENCE_MODEL=unsloth/Qwen3.8-27B-NVFP4" > "$PIS_STUB_DIR/machine.config"
  echo '{"choices":[{"message":{"content":"hi"}}]}' > "$PIS_STUB_DIR/smoke.answer"
}

test_setup_yes_full_chain() {
  seed_happy_stubs
  local out rc
  out="$(bash "$PIS" setup --yes </dev/null 2>&1)"; rc=$?
  assert_exit "$rc" 0 "setup --yes exits 0"
  assert_file "$STUB_BIN/pis" "pis wrapper installed into a PATH dir"
  grep -q 'exec' "$STUB_BIN/pis" && pass "wrapper execs the repo pis" || fail "wrapper content"
  # Probed local endpoint persisted to the machine config.
  grep -q '^PIS_MODEL_ENDPOINT=http://127.0.0.1:8000/v1$' "$PIS_STUB_DIR/machine.config" \
    && pass "machine config got probed endpoint" \
    || fail "machine config endpoint: $(cat "$PIS_STUB_DIR/machine.config")"
  assert_call "gateway add https://localhost:17670 --local --name openshell" "gateway registered"
  assert_call "provider create --name devbox-vllm --type openai --credential OPEN_AI_API_KEY=none --config OPENAI_BASE_URL=http://127.0.0.1:8000/v1" "provider created"
  assert_call "inference set --provider devbox-vllm --model unsloth/Qwen3.8-27B-NVFP4 --timeout 300" "inference routed"
  assert_call "provider profile lint" "profile linted"
  assert_call "provider profile import" "profile imported"
  assert_call "provider create --name github-push --type github-push --credential GITHUB_TOKEN=gh-token-123" "git-push provider instantiated"
  assert_call "docker build -t pi-openshell-base-agent ." "agent image built"
  assert_call "sandbox create --name smoke-" "smoke sandbox created"
  assert_call "sandbox delete" "smoke sandbox deleted"
  assert_contains "$out" "smoke: PASS" "smoke reported pass"
}

test_setup_idempotent_second_run() {
  seed_happy_stubs
  bash "$PIS" setup --yes </dev/null >/dev/null 2>&1 || fail "first setup run"
  # Reset the call log so we only observe the second run.
  rm -f "$PIS_STUB_DIR/calls.log"
  local out rc
  out="$(bash "$PIS" setup --yes </dev/null 2>&1)"; rc=$?
  assert_exit "$rc" 0 "second setup run exits 0"
  assert_no_call "gateway add" "gateway already registered"
  assert_no_call "provider create --name devbox-vllm" "provider not re-created"
  assert_call "provider update devbox-vllm --credential OPEN_AI_API_KEY=none" "provider refreshed"
  assert_file "$PIS_STUB_DIR/machine.config" "config preserved (no re-prompt)"
}

test_setup_tools_missing_fails() {
  # Remove the pi stub from PATH via a wrapper that hides it: run with a
  # PATH that lacks the stub dir only for the pi lookup is not feasible
  # (pis needs the other stubs), so assert the failure message shape by
  # pointing tools.conf at an absurd minimum version.
  local fake="$TEST_TMP/fake"
  mkdir -p "$fake/agents"
  cp "$PIS" "$fake/pis"
  cp -R "$REPO/agents/base" "$fake/agents/"
  {
    echo "openshell=99.0.0"
    echo "docker=24.0.0"
  } > "$fake/tools.conf"
  local out rc
  out="$(bash "$fake/pis" setup --yes </dev/null 2>&1)"; rc=$?
  assert_exit "$rc" 1 "setup fails when a tool is below the minimum"
  assert_contains "$out" "openshell 9.9.9 is below minimum 99.0.0" "named the offender"
}

run_tests

#!/usr/bin/env bash
# `pis doctor`: happy path, per-check failures + fix commands, exit codes.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

seed_happy_stubs() {
  printf '[{"active":true,"endpoint":"https://localhost:17670","name":"openshell"}]\n' \
    > "$PIS_STUB_DIR/gateway.list.json"
  touch "$PIS_STUB_DIR/provider.devbox-vllm"
  touch "$PIS_STUB_DIR/docker.image.pi-openshell-base-agent_latest"
  printf 'Inference:\n\n  Provider: devbox-vllm\n  Model: unsloth/Qwen3.8-27B-NVFP4\n' \
    > "$PIS_STUB_DIR/inference.get.txt"
  echo "PIS_INFERENCE_MODEL=unsloth/Qwen3.8-27B-NVFP4" > "$PIS_STUB_DIR/machine.config"
}

test_doctor_all_pass() {
  seed_happy_stubs
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 0 "doctor exits 0"
  assert_contains "$out" "all checks passed" "final line"
  assert_contains "$out" "[PASS] gateway registered" "gateway check"
  assert_contains "$out" "[PASS] gh authenticated" "gh check"
  assert_contains "$out" "[PASS] image built: pi-openshell-base-agent:latest" "image check"
  assert_contains "$out" "[PASS] provider healthy: devbox-vllm" "provider check"
  assert_contains "$out" "[PASS] model endpoint answering" "endpoint check"
  assert_contains "$out" "[PASS] package pins in sync: base" "pin check"
  assert_not_contains "$out" "[FAIL]" "no failures"
}

test_doctor_gateway_down() {
  seed_happy_stubs
  rm "$PIS_STUB_DIR/gateway.list.json"
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 1 "doctor exits non-zero"
  assert_contains "$out" "[FAIL] gateway https://localhost:17670 is not registered" "named the failure"
  assert_contains "$out" "fix: brew services restart openshell && openshell gateway add https://localhost:17670 --local --name openshell" "exact fix command"
}

test_doctor_provider_missing() {
  seed_happy_stubs
  rm "$PIS_STUB_DIR/provider.devbox-vllm"
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 1 "non-zero exit"
  assert_contains "$out" "[FAIL] provider not found: devbox-vllm" "named the failure"
  assert_contains "$out" "fix: pis provider create" "fix command"
}

test_doctor_image_not_built() {
  seed_happy_stubs
  rm "$PIS_STUB_DIR/docker.image.pi-openshell-base-agent_latest"
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 1 "non-zero exit"
  assert_contains "$out" "[FAIL] image not built: pi-openshell-base-agent:latest" "named the failure"
  assert_contains "$out" "fix: pis build base" "fix command"
}

test_doctor_gh_unauthenticated() {
  seed_happy_stubs
  touch "$PIS_STUB_DIR/fail.gh.auth"
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 1 "non-zero exit"
  assert_contains "$out" "[FAIL] gh is not authenticated" "named the failure"
  assert_contains "$out" "fix: gh auth login" "fix command"
}

test_doctor_endpoint_down() {
  seed_happy_stubs
  printf 'PIS_MODEL_ENDPOINT=http://127.0.0.1:8000/v1\n' > "$PIS_STUB_DIR/machine.config"
  echo 1 > "$PIS_STUB_DIR/curl.exit"
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 1 "non-zero exit"
  assert_contains "$out" "[FAIL] model endpoint not answering" "named the failure"
  assert_contains "$out" "fix:" "fix command present"
}

test_doctor_endpoint_unconfigured_skips() {
  seed_happy_stubs
  rm -f "$PIS_STUB_DIR/machine.config"
  echo 1 > "$PIS_STUB_DIR/curl.exit"
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 0 "unconfigured endpoint is not a failure"
  assert_contains "$out" "[SKIP] model endpoint not configured" "skip reported"
}

test_doctor_gateway_model_not_in_config_warns() {
  seed_happy_stubs
  rm -f "$PIS_STUB_DIR/machine.config"
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 0 "missing host model is a warning, not a failure"
  assert_contains "$out" "[WARN] gateway route model 'unsloth/Qwen3.8-27B-NVFP4' is not in the host config" "warn reported"
  assert_contains "$out" "pis inference set --model" "warn suggests the fix"
}

test_doctor_model_divergence_warns_not_fails() {
  seed_happy_stubs
  printf 'Inference:\n\n  Provider: devbox-vllm\n  Model: other/model\n' \
    > "$PIS_STUB_DIR/inference.get.txt"
  echo "PIS_INFERENCE_MODEL=other/model" > "$PIS_STUB_DIR/machine.config"
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 0 "divergence is a warning, not a failure"
  assert_contains "$out" "[WARN] model divergence" "divergence named"
}

test_doctor_pin_drift_fails() {
  seed_happy_stubs
  # Mutate the real base agent's Dockerfile copy in a fake repo.
  local fake="$TEST_TMP/fake"
  mkdir -p "$fake/agents"
  cp "$PIS" "$fake/pis"
  cp "$REPO/tools.conf" "$fake/"
  cp -R "$REPO/scripts" "$fake/scripts"
  cp -R "$REPO/agents/base" "$fake/agents/base"
  local tmp; tmp="$(mktemp)"
  sed 's/pi-subagents@0.56.0/pi-subagents@0.57.0/' "$fake/agents/base/Dockerfile" > "$tmp" && mv "$tmp" "$fake/agents/base/Dockerfile"
  local out rc
  out="$(bash "$fake/pis" doctor 2>&1)"; rc=$?
  assert_exit "$rc" 1 "doctor catches pin drift"
  assert_contains "$out" "package pin drift in agent 'base'" "drift named"
}

run_tests

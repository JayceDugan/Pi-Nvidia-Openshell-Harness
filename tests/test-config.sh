#!/usr/bin/env bash
# Config precedence: env > repo-local > machine > built-in defaults.
# Observed through `pis doctor`'s config line and `pis run`'s default agent.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

test_defaults() {
  local out rc
  out="$(bash "$PIS" doctor 2>&1)"; rc=$?
  # Other checks fail in the bare stub env; the config line still prints.
  assert_contains "$out" "config: gateway=https://localhost:17670" "default gateway"
  assert_contains "$out" "provider=devbox-vllm" "default provider"
  assert_contains "$out" "agent=base" "default agent"
  assert_contains "$out" "endpoint=http://127.0.0.1:8000/v1" "probed default endpoint"
}

test_machine_beats_defaults() {
  {
    echo "PIS_GATEWAY_URL=https://machine-gw:17670"
    echo "PIS_INFERENCE_PROVIDER=machprov"
    echo "PIS_INFERENCE_TIMEOUT=77"
  } > "$PIS_STUB_DIR/machine.config"
  local out
  out="$(bash "$PIS" doctor 2>&1)"
  assert_contains "$out" "gateway=https://machine-gw:17670" "machine gateway"
  assert_contains "$out" "provider=machprov" "machine provider"
}

test_repo_beats_machine() {
  echo "PIS_DEFAULT_AGENT=machagent" > "$PIS_STUB_DIR/machine.config"
  echo "PIS_DEFAULT_AGENT=repoagent" > "$PIS_STUB_DIR/repo.config"
  local proj out rc
  proj="$(make_git_project precedence-repo)"
  out="$(bash "$PIS" run "$proj" 2>&1)"; rc=$?
  assert_exit "$rc" 1 "run fails on unknown repo-agent"
  assert_contains "$out" "invalid agent 'repoagent'" "repo-local agent beats machine"
}

test_env_beats_repo() {
  echo "PIS_DEFAULT_AGENT=repoagent" > "$PIS_STUB_DIR/repo.config"
  local proj out rc
  proj="$(make_git_project precedence-env)"
  out="$(PIS_DEFAULT_AGENT=envagent bash "$PIS" run "$proj" 2>&1)"; rc=$?
  assert_exit "$rc" 1 "run fails on unknown env agent"
  assert_contains "$out" "invalid agent 'envagent'" "env agent beats repo-local"
}

test_env_endpoint_beats_probe() {
  echo "PIS_INFERENCE_MODEL=m/1" > "$PIS_STUB_DIR/machine.config"
  local out
  out="$(PIS_MODEL_ENDPOINT=http://explicit:9999/v1 bash "$PIS" provider create 2>&1)"
  assert_call "OPENAI_BASE_URL=http://explicit:9999/v1" "env endpoint wins over probe"
}

run_tests

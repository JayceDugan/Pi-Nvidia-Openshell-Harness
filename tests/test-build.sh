#!/usr/bin/env bash
# `pis build` (manifest-driven discovery, failure handling) and
# `pis agent list` (manifest validation, missing-manifest error).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

test_build_all_ok() {
  local out rc
  out="$(bash "$PIS" build all 2>&1)"; rc=$?
  assert_exit "$rc" 0 "build all exits 0"
  assert_contains "$out" "building agent: base" "discovered base from agents/"
  assert_call "docker build -t pi-openshell-base-agent ." "build script invoked"
  assert_contains "$out" "all agent images built" "success summary"
}

test_build_default_is_all() {
  local out rc
  out="$(bash "$PIS" build 2>&1)"; rc=$?
  assert_exit "$rc" 0 "bare `pis build` builds all"
  assert_call "docker build -t pi-openshell-base-agent ." "build script invoked"
}

test_build_single_failure() {
  local out rc
  echo 1 > "$PIS_STUB_DIR/docker.build.exit"
  out="$(bash "$PIS" build base 2>&1)"; rc=$?
  assert_exit "$rc" 1 "build propagates the failure"
}

test_build_unknown_agent() {
  local out rc
  out="$(bash "$PIS" build nope 2>&1)"; rc=$?
  assert_exit "$rc" 1 "unknown agent rejected"
  assert_contains "$out" "does not exist" "error names the agent"
}

test_agent_list_ok() {
  local out rc
  out="$(bash "$PIS" agent list 2>&1)"; rc=$?
  assert_exit "$rc" 0 "agent list exits 0"
  assert_contains "$out" "base" "base listed"
  assert_contains "$out" "pi-openshell-base-agent:latest" "image tag from manifest"
  assert_contains "$out" "openshell/unsloth/Qwen3.8-27B-NVFP4" "default model from manifest"
}

test_agent_list_missing_manifest() {
  local fake="$TEST_TMP/fake" out rc
  mkdir -p "$fake/agents"
  cp "$PIS" "$fake/pis"
  cp "$REPO/tools.conf" "$fake/"
  cp -R "$REPO/agents/base" "$fake/agents/"
  rm "$fake/agents/base/agent.json"
  out="$(bash "$fake/pis" agent list 2>&1)"; rc=$?
  assert_exit "$rc" 1 "missing manifest is an error"
  assert_contains "$out" "missing agent.json" "error names the missing manifest"
}

test_agent_list_bad_image_tag() {
  local fake="$TEST_TMP/fake" out rc
  mkdir -p "$fake/agents"
  cp "$PIS" "$fake/pis"
  cp "$REPO/tools.conf" "$fake/"
  cp -R "$REPO/agents/base" "$fake/agents/"
  printf '{\n  "name": "base",\n  "image": "wrong:tag",\n  "default_model": "x",\n  "description": "y"\n}\n' \
    > "$fake/agents/base/agent.json"
  out="$(bash "$fake/pis" agent list 2>&1)"; rc=$?
  assert_exit "$rc" 1 "broken tag convention is an error"
  assert_contains "$out" "breaks the tag convention" "convention named"
  assert_contains "$out" "pi-openshell-base-agent:latest" "expected tag shown"
}

run_tests

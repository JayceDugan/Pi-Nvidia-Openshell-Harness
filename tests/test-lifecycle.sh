#!/usr/bin/env bash
# Lifecycle (list/connect/delete/prune/scratch), smoke, tools-check, pins.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

test_list() {
  local out rc
  out="$(bash "$PIS" list 2>&1)"; rc=$?
  assert_exit "$rc" 0 "list exits 0"
  assert_call "sandbox list" "delegates to openshell"
}

test_connect_delete() {
  bash "$PIS" connect my-sbx >/dev/null 2>&1
  assert_call "sandbox connect my-sbx" "connect passes the name through"
  bash "$PIS" delete my-sbx >/dev/null 2>&1
  assert_call "sandbox delete my-sbx" "delete passes the name through"
  local out rc
  out="$(bash "$PIS" connect 2>&1)"; rc=$?
  assert_exit "$rc" 1 "connect requires a name"
  assert_contains "$out" "usage" "usage printed"
}

seed_error_sandboxes() {
  printf '[{"name":"bad-1","phase":"Error"},{"name":"good-1","phase":"Ready"}]\n' \
    > "$PIS_STUB_DIR/sandbox.list.json"
}

test_prune_deletes_error_only() {
  seed_error_sandboxes
  local out rc
  out="$(bash "$PIS" prune 2>&1)"; rc=$?
  assert_exit "$rc" 0 "prune exits 0"
  assert_call "sandbox delete bad-1" "errored sandbox deleted"
  assert_no_call "sandbox delete good-1" "ready sandbox untouched"
}

test_prune_dry_run() {
  seed_error_sandboxes
  local out rc
  out="$(bash "$PIS" prune --dry-run 2>&1)"; rc=$?
  assert_exit "$rc" 0 "dry-run exits 0"
  assert_no_call "sandbox delete" "nothing deleted"
  assert_contains "$out" "(dry run)" "dry run announced"
}

test_scratch_creates_when_missing() {
  local dir out rc
  dir="$(mktemp -d)"
  out="$(bash "$PIS" scratch "$dir" 2>&1)"; rc=$?
  assert_exit "$rc" 0 "scratch exits 0"
  assert_call "sandbox create --name pi-scratch --from pi-openshell-base-agent:latest --upload $dir --detach" "persistent scratch sandbox created with upload"
  assert_contains "$out" "pis connect pi-scratch" "connect command printed"
}

test_smoke_pass() {
  echo '{"choices":[{"message":{"content":"hi"}}]}' > "$PIS_STUB_DIR/smoke.answer"
  local out rc
  out="$(bash "$PIS" smoke 2>&1)"; rc=$?
  assert_exit "$rc" 0 "smoke exits 0"
  assert_call "sandbox create --name smoke-" "throwaway sandbox created"
  assert_call "inference.local" "model answered through inference.local"
  assert_call "sandbox delete" "throwaway sandbox cleaned up"
  assert_contains "$out" "smoke: PASS" "pass announced"
}

test_smoke_fail() {
  local out rc
  out="$(bash "$PIS" smoke 2>&1)"; rc=$?
  assert_exit "$rc" 1 "smoke exits non-zero on failure"
  assert_contains "$out" "smoke: FAIL" "failure announced"
  assert_contains "$out" "pis doctor" "points at doctor"
}

test_tools_check() {
  local out rc
  out="$(bash "$PIS" tools-check 2>&1)"; rc=$?
  assert_exit "$rc" 0 "tools-check exits 0"
  assert_contains "$out" "ok: openshell 9.9.9" "openshell version checked"
}

test_pins_in_sync() {
  local out rc
  out="$(bash "$REPO/scripts/pin-drift.sh" 2>&1)"; rc=$?
  assert_exit "$rc" 0 "pin check passes on the real repo"
  assert_contains "$out" "ok: base package pins in sync" "base reported in sync"
}

test_pins_drift_detected() {
  local fake="$TEST_TMP/fake" out rc
  mkdir -p "$fake/agents"
  cp "$PIS" "$fake/pis"
  cp "$REPO/tools.conf" "$fake/"
  cp -R "$REPO/scripts" "$fake/scripts"
  cp -R "$REPO/agents/base" "$fake/agents/base"
  local tmp; tmp="$(mktemp)"
  sed 's/pi-web-access@0.24.2/pi-web-access@9.9.9/' "$fake/agents/base/Dockerfile" > "$tmp" \
    && mv "$tmp" "$fake/agents/base/Dockerfile"
  out="$(bash "$fake/scripts/pin-drift.sh" base 2>&1)"; rc=$?
  assert_exit "$rc" 1 "drift is an error"
  assert_contains "$out" "DRIFT" "drift reported"
  assert_contains "$out" "pi-web-access" "the drifted pin named"
}

run_tests

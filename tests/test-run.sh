#!/usr/bin/env bash
# `pis run`: happy path (create -> double upload -> git config -> pi -> delete),
# keep-on-abnormal-exit, naming, --agent.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

sandbox_name_from() { # output -> name
  printf '%s\n' "$1" | grep '^Sandbox: ' | head -1 | awk '{print $2}'
}

test_run_happy_path() {
  local proj out rc name
  proj="$(make_git_project cool-project-xyz)"
  out="$(cd "$proj" && bash "$PIS" 2>&1)"; rc=$?
  assert_exit "$rc" 0 "run exits 0 on clean pi exit"
  name="$(sandbox_name_from "$out")"
  [ -n "$name" ] && pass "sandbox name generated: $name" || fail "no sandbox name in output"
  [ "${#name}" -le 19 ] && pass "name within the 19-char limit" || fail "name too long: $name"
  case "$name" in
    coolprojectxyz-*) pass "name starts with the project slug" ;;
    *) fail "name does not start with slug: $name" ;;
  esac
  assert_call "sandbox create --name $name --from pi-openshell-base-agent:latest --detach --env GITHUB_TOKEN=gh-token-123 --no-credential-warnings" "sandbox created with generated name + gh token"
  assert_call "sleep infinity" "main process keeps the sandbox alive"
  assert_call "sandbox upload $name $proj /sandbox" "project uploaded"
  assert_call "sandbox upload $name $proj/.git /sandbox/cool-project-xyz" ".git uploaded separately"
  assert_call "credential.helper" "push credential helper configured in-sandbox"
  assert_call "git remote set-url origin" "SSH origin rewritten to HTTPS in the sandbox copy"
  assert_call "https://github.com/acme/cool-project-xyz.git" "rewritten origin is the https form"
  assert_call "exec\\ pi" "pi launched in the sandbox"
  assert_call "sandbox delete $name" "sandbox deleted on clean exit"
  assert_contains "$out" "Pull the agent's commits" "host-side next step printed"
}

test_run_keeps_sandbox_on_abnormal_exit() {
  local proj out rc name
  proj="$(make_git_project kept-project)"
  echo 130 > "$PIS_STUB_DIR/pi.exit"
  out="$(bash "$PIS" run "$proj" 2>&1)"; rc=$?
  assert_exit "$rc" 130 "run propagates pi's abnormal exit"
  name="$(sandbox_name_from "$out")"
  assert_no_call "sandbox delete" "sandbox NOT deleted on abnormal exit"
  assert_contains "$out" "kept for inspection" "keep-on-abnormal-exit announced"
  assert_contains "$out" "pis connect $name" "continue command printed"
}

test_run_requires_git_repo() {
  local dir out rc
  dir="$(mktemp -d)"
  out="$(bash "$PIS" run "$dir" 2>&1)"; rc=$?
  assert_exit "$rc" 1 "run rejects a non-git dir"
  assert_contains "$out" "not a git repository" "error names the reason"
}

test_run_agent_flag() {
  local proj out rc
  proj="$(make_git_project agent-flag-proj)"
  out="$(bash "$PIS" --agent base "$proj" 2>&1)"; rc=$?
  assert_exit "$rc" 0 "pis --agent <name> <dir> runs"
  assert_call "sandbox create --name" "sandbox created"
  out="$(bash "$PIS" run --agent nope "$proj" 2>&1)"; rc=$?
  assert_exit "$rc" 1 "unknown agent rejected"
  assert_contains "$out" "invalid agent 'nope'" "agent named"
}

test_run_uses_default_agent_image() {
  local proj out rc
  proj="$(make_git_project default-agent-proj)"
  out="$(bash "$PIS" run "$proj" 2>&1)"; rc=$?
  assert_exit "$rc" 0 "run with default agent"
  assert_call "--from pi-openshell-base-agent:latest" "default agent image used"
}

run_tests

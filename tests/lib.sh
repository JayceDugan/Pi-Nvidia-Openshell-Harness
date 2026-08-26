#!/usr/bin/env bash
# Test library for the pis stub-based test suite. A test file sources this,
# defines test_* functions, and lib runs them all. Assertions observe only
# external behavior: exit codes, stdout, config files, and the argv handed to
# the stub external CLIs (recorded in $PIS_STUB_DIR/calls.log).
set -u

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

TEST_TMP="$(mktemp -d)"
STUB_BIN="$TEST_TMP/bin"
PIS_STUB_DIR="$TEST_TMP/stub"
mkdir -p "$STUB_BIN" "$PIS_STUB_DIR" "$TEST_TMP/home"
for s in "$REPO/tests/fixtures/stubs/"*; do
  ln -s "$s" "$STUB_BIN/$(basename "$s")"
done
export PATH="$STUB_BIN:$PATH"
export HOME="$TEST_TMP/home"
export PIS_CONFIG_FILE="$PIS_STUB_DIR/machine.config"
export PIS_REPO_CONFIG_FILE="$PIS_STUB_DIR/repo.config"
export PIS_STUB_DIR

export PIS="$REPO/pis"

FAILURES=0
TEST_NAME=""

pass() { echo "    PASS: $*"; }
fail() { echo "    FAIL: $*" >&2; FAILURES=$((FAILURES + 1)); }

assert_eq() { # got, want, label
  if [ "$1" = "$2" ]; then pass "$3"; else fail "$3: got '$1' want '$2'"; fi
}
assert_contains() { # haystack, needle, label
  if printf '%s' "$1" | grep -qF -- "$2"; then pass "$3"; else
    fail "$3: missing '$2' in output"
  fi
}
assert_not_contains() { # haystack, needle, label
  if printf '%s' "$1" | grep -qF -- "$2"; then
    fail "$3: unexpectedly contains '$2'"
  else pass "$3"; fi
}
assert_exit() { # got, want, label
  if [ "$1" -eq "$2" ]; then pass "$3"; else fail "$3: exit $1 want $2"; fi
}
assert_file() { # path, label
  if [ -f "$1" ]; then pass "$2"; else fail "$2: $1 not found"; fi
}

# The recorded argv of a stub tool (one line per call, %q-quoted args).
calls() { cat "$PIS_STUB_DIR/calls.log" 2>/dev/null || true; }
assert_call() { # needle, label — a substring of the recorded openshell/etc. argv
  if calls | grep -qF -- "$1"; then pass "$2"; else
    fail "$2: no call matching '$1'; log was:"
    calls | sed 's/^/      /' >&2
  fi
}
assert_no_call() { # needle, label
  if calls | grep -qF -- "$1"; then fail "$2: unexpected call '$1'"; else pass "$2"; fi
}

make_git_project() { # $1=dir name -> echoes absolute path of a scratch git repo
  local dir="$TEST_TMP/$1"
  mkdir -p "$dir"
  (
    cd "$dir" || return 1
    git init -q
    git config user.name test
    git config user.email test@example.com
    echo hello > README.md
    git add README.md
    git commit -qm init
    git remote add origin "git@github.com:acme/$1.git"
  )
  printf '%s' "$dir"
}

# Fresh stub state for each test (isolated calls.log + provider/gateway/image state).
reset_stub_env() {
  rm -rf "$PIS_STUB_DIR"
  mkdir -p "$PIS_STUB_DIR"
}

# Run every test_* function in the sourced file.
run_tests() {
  local fn rc total=0
  for fn in $(compgen -A function | grep '^test_' | sort); do
    reset_stub_env
    export TEST_NAME="$fn"
    echo "== $fn"
    "$fn"
    total=$((total + 1))
  done
  if [ "$FAILURES" -gt 0 ]; then
    echo "FAILED: $FAILURES assertion(s) across $total test(s)" >&2
    rc=1
  else
    echo "ok: $total test(s)"
    rc=0
  fi
  rm -rf "$TEST_TMP"
  exit "$rc"
}

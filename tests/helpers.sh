# Test helpers. Sourced by tests/run.sh for every test function.

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$TESTS_DIR/.." && pwd)"
OPX="$REPO_DIR/bin/opx"

setup_sandbox() {
  SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/opx-test.XXXXXX")"
  SANDBOX="$(cd "$SANDBOX" && pwd -P)"
  export HOME="$SANDBOX/home"
  export STUB_STATE="$SANDBOX/state"
  mkdir -p "$HOME" "$STUB_STATE/keychain"
  export PATH="$TESTS_DIR/stubs:$PATH"
  local tool
  for tool in op security pbpaste pbcopy; do
    # Never let a test reach the real Keychain, clipboard or 1Password.
    [ "$(command -v "$tool")" = "$TESTS_DIR/stubs/$tool" ] || fail "stub for $tool is not first on PATH"
  done
  export USER="${USER:-tester}"
  unset OP_SERVICE_ACCOUNT_TOKEN OP_CONNECT_HOST OP_CONNECT_TOKEN STUB_OP_EXIT
  printf '[]' >"$STUB_STATE/environments.json"
  printf '[]' >"$STUB_STATE/vaults.json"
  : >"$STUB_STATE/op.log"
  cd "$HOME"
}

teardown_sandbox() {
  cd /
  [ -n "${SANDBOX:-}" ] && rm -rf "$SANDBOX"
}

fail() {
  printf '    %s\n' "$*" >&2
  exit 1
}

# run_opx <args...>: runs bin/opx, sets $status, $stdout, $stderr.
run_opx() {
  local out="$SANDBOX/stdout" err="$SANDBOX/stderr"
  set +e
  "$OPX" "$@" >"$out" 2>"$err" </dev/null
  status=$?
  set -e
  stdout="$(cat "$out")"
  stderr="$(cat "$err")"
}

assert_status() {
  [ "$status" -eq "$1" ] || fail "expected status $1, got $status; stderr: $stderr"
}

assert_contains() {
  case "$1" in
    *"$2"*) ;;
    *) fail "expected to contain [$2], got: [$1]" ;;
  esac
}

assert_not_contains() {
  case "$1" in
    *"$2"*) fail "expected NOT to contain [$2], got: [$1]" ;;
    *) ;;
  esac
}

assert_eq() {
  [ "$1" = "$2" ] || fail "expected [$2], got [$1]"
}

# make_project <dir> <.op.env content>: creates dir (relative to $HOME if not absolute) with .op.env.
make_project() {
  local dir="$1"
  case "$dir" in /*) ;; *) dir="$HOME/$dir" ;; esac
  mkdir -p "$dir"
  printf '%s\n' "$2" >"$dir/.op.env"
}

# a valid-looking token: ops_ followed by 220 x characters
fake_token() {
  local t="ops_" i=0
  while [ $i -lt 220 ]; do t="${t}x"; i=$((i + 1)); done
  printf '%s' "${1:-}$t"
}

# run_fn <command...>: runs a shell function from lib/ in a subshell (so `die` cannot end the test),
# sets $status, $stdout, $stderr.
run_fn() {
  local out="$SANDBOX/stdout" err="$SANDBOX/stderr"
  set +e
  ( set -e; "$@" ) >"$out" 2>"$err"
  status=$?
  set -e
  stdout="$(cat "$out")"
  stderr="$(cat "$err")"
}

# load_libs: source lib/common.sh and the given lib names (without .sh).
load_libs() {
  source "$REPO_DIR/lib/common.sh"
  local name
  for name in "$@"; do source "$REPO_DIR/lib/$name.sh"; done
}

# fixture_environments: write the standard environments.json used by Environment tests.
fixture_environments() {
  cat >"$STUB_STATE/environments.json" <<'JSON'
[
  {"id": "idacme", "name": "myapp · acme"},
  {"id": "idglobex", "name": "myapp · globex"},
  {"id": "iddev", "name": "DEV"},
  {"id": "iddup1", "name": "myapp · dup"},
  {"id": "iddup2", "name": "myapp · dup"}
]
JSON
}

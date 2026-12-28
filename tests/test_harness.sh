# Sanity checks for the stubs themselves.

test_stub_security_roundtrip() {
  security add-generic-password -U -a "$USER" -s svc -w secret123 -j "opx-root:/a b"
  assert_eq "$(security find-generic-password -a "$USER" -s svc -w)" "secret123"
  assert_contains "$(security find-generic-password -a "$USER" -s svc)" '"icmt"<blob>="opx-root:/a b"'
  set +e; security find-generic-password -a "$USER" -s missing -w >/dev/null 2>&1; rc=$?; set -e
  assert_eq "$rc" "44"
}

test_stub_op_run_execs_command() {
  out="$(OP_SERVICE_ACCOUNT_TOKEN=tok123 op run --environment e1 -- sh -c 'echo $STUB_SECRET')"
  assert_eq "$out" "supersecretvalue"
  assert_contains "$(cat "$STUB_STATE/op.log")" "token=tok123"
  assert_contains "$(cat "$STUB_STATE/op.log")" "run --environment e1 -- sh -c"
}

# Meta-test: a failing test must be reported as FAIL by run.sh (guards the EXIT-trap status bug).
test_runner_reports_failures() {
  local dir="$SANDBOX/meta"
  mkdir -p "$dir"
  cp "$TESTS_DIR/run.sh" "$TESTS_DIR/helpers.sh" "$dir/"
  ln -s "$TESTS_DIR/stubs" "$dir/stubs"
  printf '%s\n' 'test_always_fails() { fail "boom"; }' 'test_failing_command_fails() { false; true; }' >"$dir/test_meta.sh"
  set +e; out="$(bash "$dir/run.sh" 2>/dev/null)"; rc=$?; set -e
  assert_contains "$out" "FAIL test_always_fails"
  assert_contains "$out" "FAIL test_failing_command_fails"
  assert_eq "$rc" "1"
}

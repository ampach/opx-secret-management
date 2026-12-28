# install.sh

_install() {
  set +e
  out="$(bash "$REPO_DIR/install.sh" --prefix "$SANDBOX/prefix" 2>&1)"
  rc=$?
  set -e
}

test_install_creates_symlink() {
  _install
  assert_eq "$rc" "0"
  [ -L "$SANDBOX/prefix/opx" ] || fail "no symlink created"
  assert_eq "$(readlink "$SANDBOX/prefix/opx")" "$REPO_DIR/bin/opx"
  assert_contains "$("$SANDBOX/prefix/opx" --version)" "0.2.0"
  assert_contains "$out" "/plugin marketplace add ampach/opx-secret-management"
  assert_contains "$out" "/plugin install opx@opx-secret-management"
}

test_install_is_idempotent() {
  _install
  _install
  assert_eq "$rc" "0"
  assert_eq "$(readlink "$SANDBOX/prefix/opx")" "$REPO_DIR/bin/opx"
}

test_install_refuses_regular_file() {
  mkdir -p "$SANDBOX/prefix"
  printf 'mine\n' >"$SANDBOX/prefix/opx"
  _install
  [ "$rc" -ne 0 ] || fail "expected failure"
  assert_eq "$(cat "$SANDBOX/prefix/opx")" "mine"
}

test_install_warns_when_prefix_not_on_path() {
  _install
  assert_contains "$out" "not on your PATH"
}

test_install_rejects_old_op() {
  export STUB_OP_VERSION=2.30.1
  _install
  [ "$rc" -ne 0 ] || fail "expected failure for old op"
  assert_contains "$out" "too old"
}

test_examples_parse() {
  load_libs config
  mkdir -p "$HOME/a" "$HOME/b"
  cp "$REPO_DIR/examples/.op.env" "$HOME/a/.op.env"
  cp "$REPO_DIR/examples/.op.env.multi" "$HOME/b/.op.env"
  load_config "$HOME/a"
  assert_eq "$CFG_ENVIRONMENT" "myapp · dev"
  load_config "$HOME/b"
  assert_eq "$CFG_ENV_PREFIX" "myapp · "
  assert_eq "$CFG_SHARED" ".env.shared"
}

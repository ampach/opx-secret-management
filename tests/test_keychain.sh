# Keychain token storage and project-root binding (lib/keychain.sh).

test_store_and_read_roundtrip() {
  load_libs keychain
  token_store op-sa-x "/p/root" "$(fake_token)"
  run_fn token_read op-sa-x
  assert_status 0
  assert_eq "$stdout" "$(fake_token)"
  run_fn token_bound_root op-sa-x
  assert_eq "$stdout" "/p/root"
}

test_read_missing_returns_1() {
  load_libs keychain
  run_fn token_read op-sa-none
  assert_status 1
  assert_eq "$stdout" ""
}

test_validate_strips_whitespace() {
  load_libs keychain
  run_fn token_validate "  $(fake_token)
"
  assert_status 0
  assert_eq "$stdout" "$(fake_token)"
}

test_validate_rejects_short_and_wrong_prefix() {
  load_libs keychain
  run_fn token_validate "ops_short"
  assert_status 1
  run_fn token_validate "$(fake_token | sed 's/^ops_/abc_/')"
  assert_status 1
}

test_require_missing_token() {
  load_libs keychain
  run_fn token_require op-sa-x /x/a
  assert_status 4
  assert_contains "$stderr" "opx token set"
}

test_require_bound_elsewhere() {
  load_libs keychain
  token_store op-sa-x "/x/a" "$(fake_token)"
  run_fn token_require op-sa-x /x/b
  assert_status 4
  assert_contains "$stderr" "/x/a"
  assert_contains "$stderr" "/x/b"
  assert_not_contains "$stderr" "$(fake_token)"
}

test_require_returns_token_for_bound_root() {
  load_libs keychain
  token_store op-sa-x "/x/a" "$(fake_token)"
  run_fn token_require op-sa-x /x/a
  assert_status 0
  assert_eq "$stdout" "$(fake_token)"
}

test_binding_with_space_and_unicode_root() {
  load_libs keychain
  token_store op-sa-x "/tmp/my proj/客户" "$(fake_token)"
  assert_contains "$(security find-generic-password -a "$USER" -s op-sa-x)" '=0x'
  run_fn token_bound_root op-sa-x
  assert_eq "$stdout" "/tmp/my proj/客户"
  run_fn token_require op-sa-x "/tmp/my proj/客户"
  assert_status 0
}

test_remove_deletes_entry() {
  load_libs keychain
  token_store op-sa-x "/x/a" "$(fake_token)"
  token_remove op-sa-x
  run_fn token_read op-sa-x
  assert_status 1
}

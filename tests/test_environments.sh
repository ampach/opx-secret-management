# Environment listing and resolution (lib/environments.sh).

P="myapp · "

test_full_name_prepends_once() {
  load_libs environments
  assert_eq "$(env_full_name "$P" acme)" "myapp · acme"
  assert_eq "$(env_full_name "$P" "myapp · acme")" "myapp · acme"
  assert_eq "$(env_full_name "" DEV)" "DEV"
}

test_prefix_with_middle_dot_matches() {
  load_libs environments
  fixture_environments
  run_fn env_resolve_id "$P" globex
  assert_status 0
  assert_eq "$stdout" "idglobex"
}

test_unknown_lists_available() {
  load_libs environments
  fixture_environments
  run_fn env_resolve_id "$P" nosuch
  assert_status 6
  assert_contains "$stderr" "acme"
  assert_contains "$stderr" "globex"
  assert_not_contains "$stderr" "DEV"
}

test_duplicate_fails() {
  load_libs environments
  fixture_environments
  run_fn env_resolve_id "$P" dup
  assert_status 6
  assert_contains "$stderr" "dup"
}

test_names_stripped_without_prefix_lists_all() {
  load_libs environments
  fixture_environments
  run_fn env_names_stripped ""
  assert_contains "$stdout" "DEV"
  assert_contains "$stdout" "myapp · acme"
  run_fn env_names_stripped "$P"
  assert_eq "$stdout" "$(printf '%s\n' acme dup globex)"
}

test_op_failure_is_exit_7() {
  load_libs environments
  export STUB_OP_EXIT=1
  run_fn env_resolve_id "$P" acme
  assert_status 7
}

test_names_op_failure_is_exit_7() {
  load_libs environments
  export STUB_OP_EXIT=1
  run_fn env_names_stripped "$P"
  assert_status 7
}

# The opx command end to end (bin/opx) against stubs.

MULTI_OP_ENV='OP_TOKEN=op-sa-proj
OP_ENV_PREFIX="myapp · "
OP_SHARED=.env.shared'

# _project [op.env content]: project at $HOME/proj with token stored and bound, shared file present.
_project() {
  make_project proj "${1:-$MULTI_OP_ENV}"
  printf 'SHARED_A=op://v/i/f\n' >"$HOME/proj/.env.shared"
  security add-generic-password -U -a "$USER" -s op-sa-proj -w "$(fake_token)" -j "opx-root:$HOME/proj"
  fixture_environments
  cd "$HOME/proj"
}

test_no_project_runs_command_unchanged() {
  run_opx sh -c 'exit 3'
  assert_status 3
  assert_contains "$stderr" "no .op.env"
  assert_eq "$(cat "$STUB_STATE/op.log")" ""
}

test_run_passes_token_env_and_shared() {
  _project
  run_opx --env acme sh -c 'echo ran:$STUB_SECRET'
  assert_status 0
  assert_contains "$stdout" "ran:supersecretvalue"
  assert_contains "$(cat "$STUB_STATE/op.log")" "run --env-file=$HOME/proj/.env.shared --environment idacme -- env -u OP_SERVICE_ACCOUNT_TOKEN sh -c"
  assert_contains "$(grep '^run ' "$STUB_STATE/op.log")" "token=$(fake_token)"
}

test_no_shared_flag_omits_env_file() {
  _project
  run_opx --env acme --no-shared true
  assert_status 0
  assert_not_contains "$(grep '^run ' "$STUB_STATE/op.log")" "--env-file"
}

test_stray_global_token_ignored() {
  _project
  export OP_SERVICE_ACCOUNT_TOKEN=globaltoken OP_CONNECT_HOST=h OP_CONNECT_TOKEN=c
  run_opx --env acme true
  assert_status 0
  assert_not_contains "$(cat "$STUB_STATE/op.log")" "globaltoken"
}

test_env_flag_beats_local_beats_committed() {
  _project "$MULTI_OP_ENV
OP_ENVIRONMENT=dup"
  printf 'OP_ENVIRONMENT=globex\n' >"$HOME/proj/.op.env.local"
  run_opx true
  assert_contains "$(grep '^run ' "$STUB_STATE/op.log")" "--environment idglobex"
  : >"$STUB_STATE/op.log"
  run_opx --env acme true
  assert_contains "$(grep '^run ' "$STUB_STATE/op.log")" "--environment idacme"
}

test_no_environment_chosen_lists() {
  _project
  run_opx true
  assert_status 6
  assert_contains "$stderr" "acme"
  assert_contains "$stderr" "globex"
}

test_command_runs_in_caller_cwd() {
  _project
  mkdir -p "$HOME/proj/sub/dir" && cd "$HOME/proj/sub/dir"
  run_opx --env acme pwd
  assert_eq "$stdout" "$HOME/proj/sub/dir"
}

test_exit_code_passthrough() {
  _project
  run_opx --env acme sh -c 'exit 42'
  assert_status 42
}

test_double_dash_runs_command_named_like_subcommand() {
  _project
  mkdir -p "$SANDBOX/bin" && printf '#!/bin/sh\necho project-list-ran\n' >"$SANDBOX/bin/list" && chmod +x "$SANDBOX/bin/list"
  export PATH="$SANDBOX/bin:$PATH"
  run_opx --env acme -- list
  assert_status 0
  assert_contains "$stdout" "project-list-ran"
}

test_dotenv_guard_blocks_run() {
  _project
  printf 'A=1\n' >"$HOME/proj/.env"
  run_opx --env acme true
  assert_status 5
  assert_eq "$(grep -c '^run ' "$STUB_STATE/op.log" || true)" "0"
}

test_missing_token_blocks_run() {
  make_project proj "$MULTI_OP_ENV"
  printf 'SHARED_A=op://v/i/f\n' >"$HOME/proj/.env.shared"
  cd "$HOME/proj"
  run_opx --env acme true
  assert_status 4
  assert_contains "$stderr" "opx token set"
}

test_token_set_from_clipboard_and_clears() {
  make_project proj "$MULTI_OP_ENV"
  cd "$HOME/proj"
  printf '  %s\n' "$(fake_token)" >"$STUB_STATE/clipboard"
  run_opx token set
  assert_status 0
  assert_contains "$stdout" "ops_"
  assert_contains "$stdout" "224"
  assert_not_contains "$stdout$stderr" "$(fake_token)"
  assert_eq "$(cat "$STUB_STATE/clipboard")" ""
  assert_eq "$(cat "$STUB_STATE/keychain/op-sa-proj")" "$(fake_token)"
  assert_eq "$(cat "$STUB_STATE/keychain/op-sa-proj.comment")" "opx-root:$HOME/proj"
}

test_token_set_rejects_invalid_clipboard() {
  make_project proj "$MULTI_OP_ENV"
  cd "$HOME/proj"
  printf 'hello world\n' >"$STUB_STATE/clipboard"
  run_opx token set
  assert_status 2
  [ ! -f "$STUB_STATE/keychain/op-sa-proj" ] || fail "invalid token was stored"
}

test_token_set_rebind_requires_force() {
  make_project proj "$MULTI_OP_ENV"
  security add-generic-password -U -a "$USER" -s op-sa-proj -w "$(fake_token)" -j "opx-root:/elsewhere"
  cd "$HOME/proj"
  fake_token >"$STUB_STATE/clipboard"
  run_opx token set
  assert_status 2
  assert_contains "$stderr" "--force"
  fake_token >"$STUB_STATE/clipboard"
  run_opx token set --force
  assert_status 0
  assert_eq "$(cat "$STUB_STATE/keychain/op-sa-proj.comment")" "opx-root:$HOME/proj"
}

test_token_remove_deletes_entry() {
  _project
  run_opx token remove
  assert_status 0
  run_opx status
  assert_contains "$stdout" "token: missing"
}

test_names_never_prints_values() {
  _project
  printf '[{"name":"API_KEY","value":"supersecretvalue","concealed":true},{"name":"HOST","value":"h.example.com","concealed":false}]' >"$STUB_STATE/secrets-idacme.json"
  run_opx names acme
  assert_status 0
  assert_eq "$stdout" "$(printf '%s\n' API_KEY HOST)"
  assert_not_contains "$stdout$stderr" "supersecretvalue"
  assert_not_contains "$stdout$stderr" "h.example.com"
}

test_list_shows_stripped_names() {
  _project
  run_opx list
  assert_status 0
  assert_contains "$stdout" "acme"
  assert_not_contains "$stdout" "myapp · acme"
}

test_status_and_check_never_print_token() {
  _project
  run_opx status
  assert_status 0
  assert_contains "$stdout" "$HOME/proj"
  assert_contains "$stdout" "token: present"
  assert_not_contains "$stdout$stderr" "$(fake_token)"
  printf '[{"id":"v1","name":"myapp-shared"}]' >"$STUB_STATE/vaults.json"
  run_opx token check
  assert_status 0
  assert_contains "$stdout" "myapp-shared"
  assert_contains "$stderr" "over-scoped"
  assert_contains "$stdout" "ops_"
  assert_not_contains "$stdout$stderr" "$(fake_token)"
}

test_check_shared_failure_is_exit_7() {
  _project
  export STUB_OP_EXIT=1
  run_opx check-shared
  assert_status 7
}

test_check_shared_success() {
  _project
  run_opx check-shared
  assert_status 0
  assert_contains "$(grep '^run ' "$STUB_STATE/op.log")" "--env-file=$HOME/proj/.env.shared"
}

test_unknown_option_is_usage_error() {
  _project
  run_opx --bogus true
  assert_status 2
}

test_missing_command_is_usage_error() {
  _project
  run_opx --env acme
  assert_status 2
}

test_version_prints_current() {
  run_opx --version
  assert_status 0
  assert_contains "$stdout" "0.2.0"
}

test_works_through_symlink() {
  mkdir -p "$SANDBOX/bin" && ln -s "$OPX" "$SANDBOX/bin/opx"
  set +e; out="$("$SANDBOX/bin/opx" --version 2>&1)"; rc=$?; set -e
  assert_eq "$rc" "0"
  assert_contains "$out" "0.2.0"
}

# --- final review fixes ---

test_child_does_not_get_token() {
  _project
  run_opx --env acme sh -c 'echo "[${OP_SERVICE_ACCOUNT_TOKEN:-}]"'
  assert_status 0
  assert_eq "$stdout" "[]"
}

_git() { git -c user.email=t@example.com -c user.name=t -c init.defaultBranch=main "$@" >/dev/null 2>&1; }

test_worktree_shares_main_checkout_token() {
  _project
  printf '.op.env.local\n' >"$HOME/proj/.gitignore"
  _git -C "$HOME/proj" init && _git -C "$HOME/proj" add -A && _git -C "$HOME/proj" commit -m init
  fake_token >"$STUB_STATE/clipboard"
  run_opx token set --force
  assert_status 0
  _git -C "$HOME/proj" worktree add "$HOME/wt" -b wt
  cd "$HOME/wt"
  run_opx --env acme true
  assert_status 0
}

test_nested_project_in_same_repo_has_its_own_binding() {
  _project
  make_project proj/child 'OP_TOKEN=op-sa-proj
OP_ENVIRONMENT=acme'
  _git -C "$HOME/proj" init && _git -C "$HOME/proj" add -A && _git -C "$HOME/proj" commit -m init
  fake_token >"$STUB_STATE/clipboard"
  run_opx token set --force
  cd "$HOME/proj/child"
  run_opx true
  assert_status 4
}

# --- opx init ---

test_init_with_flags_writes_file() {
  load_libs config
  mkdir -p "$HOME/newp" && _git -C "$HOME/newp" init && cd "$HOME/newp"
  run_opx init --token op-sa-n --prefix "n · " --shared .env.shared
  assert_status 0
  load_config "$HOME/newp"
  assert_eq "$CFG_TOKEN" "op-sa-n"
  assert_eq "$CFG_ENV_PREFIX" "n · "
  assert_eq "$CFG_SHARED" ".env.shared"
  assert_eq "$CFG_ENVIRONMENT" ""
  assert_contains "$(cat "$HOME/newp/.gitignore")" ".op.env.local"
  assert_contains "$stdout" "opx token set"
  assert_contains "$stderr" ".env.shared"
  assert_eq "$(cat "$STUB_STATE/op.log")" ""
  assert_eq "$(ls "$STUB_STATE/keychain")" ""
}

test_init_defaults_without_tty() {
  load_libs config
  mkdir -p "$HOME/plain" && cd "$HOME/plain"
  run_opx init
  assert_status 0
  load_config "$HOME/plain"
  assert_eq "$CFG_TOKEN" "op-sa-plain"
  assert_not_contains "$(cat "$HOME/plain/.op.env")" "OP_ENV_PREFIX"
}

test_init_prompts_when_tty() {
  load_libs config
  mkdir -p "$HOME/tp" && cd "$HOME/tp"
  set +e
  printf '\nmyapp · \nacme\n\n' | OPX_FORCE_TTY=1 "$OPX" init >"$SANDBOX/out" 2>"$SANDBOX/err"
  status=$?
  set -e
  assert_status 0
  load_config "$HOME/tp"
  assert_eq "$CFG_TOKEN" "op-sa-tp"
  assert_eq "$CFG_ENV_PREFIX" "myapp · "
  assert_eq "$CFG_ENVIRONMENT" "acme"
  assert_eq "$CFG_SHARED" ""
}

test_init_refuses_existing() {
  make_project ex 'OP_TOKEN=op-sa-keep'
  cd "$HOME/ex"
  run_opx init --token op-sa-new
  assert_status 2
  assert_eq "$(cat "$HOME/ex/.op.env")" "OP_TOKEN=op-sa-keep"
}

test_init_nested_requires_flag() {
  make_project parent 'OP_TOKEN=op-sa-parent'
  mkdir -p "$HOME/parent/child" && cd "$HOME/parent/child"
  run_opx init
  assert_status 2
  [ ! -e "$HOME/parent/child/.op.env" ] || fail "nested .op.env written without --force-nested"
  run_opx init --force-nested
  assert_status 0
  [ -f "$HOME/parent/child/.op.env" ] || fail "no .op.env with --force-nested"
}

test_init_rejects_unrepresentable_value() {
  mkdir -p "$HOME/bad" && cd "$HOME/bad"
  run_opx init --environment 'a"b'
  assert_status 2
  [ ! -e "$HOME/bad/.op.env" ] || fail "file written for an unrepresentable value"
}

test_init_refuses_home() {
  cd "$HOME"
  run_opx init --force-nested
  assert_status 2
  [ ! -e "$HOME/.op.env" ] || fail "created ~/.op.env"
}

test_init_refuses_dangling_symlink() {
  mkdir -p "$HOME/ln" "$HOME/elsewhere" && cd "$HOME/ln"
  ln -s "$HOME/elsewhere/target" .op.env
  run_opx init --token op-sa-x
  assert_status 2
  [ ! -e "$HOME/elsewhere/target" ] || fail "wrote through a dangling symlink"
}

test_init_rejects_absolute_shared() {
  mkdir -p "$HOME/abs" && cd "$HOME/abs"
  run_opx init --shared /etc/hosts
  assert_status 2
  [ ! -e "$HOME/abs/.op.env" ] || fail "file written with an absolute OP_SHARED"
}

test_init_prefix_prompt_shows_example() {
  mkdir -p "$HOME/px" && cd "$HOME/px"
  set +e
  printf '\n\n\n\n' | OPX_FORCE_TTY=1 "$OPX" init >"$SANDBOX/out" 2>"$SANDBOX/err"
  set -e
  assert_contains "$(cat "$SANDBOX/err")" 'e.g. "myapp · "'
}

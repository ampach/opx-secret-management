# Helpers that write .op.env (lib/init.sh).

_git() { git -c user.email=t@example.com -c user.name=t -c init.defaultBranch=main "$@" >/dev/null 2>&1; }

test_default_token_slug() {
  load_libs init
  mkdir -p "$HOME/My App.v2" "$HOME/myapp"
  assert_eq "$(init_default_token "$HOME/My App.v2")" "op-sa-my-app-v2"
  assert_eq "$(init_default_token "$HOME/myapp")" "op-sa-myapp"
}

test_quote_bare_and_quoted() {
  load_libs init
  assert_eq "$(init_quote op-sa-x)" "op-sa-x"
  assert_eq "$(init_quote "myapp · ")" '"myapp · "'
  run_fn init_quote 'a"b'
  assert_status 1
}

test_init_prefix_round_trips() {
  load_libs init config
  mkdir -p "$HOME/p"
  init_render op-sa-x "myapp · " acme .env.shared >"$HOME/p/.op.env"
  load_config "$HOME/p"
  assert_eq "$CFG_TOKEN" "op-sa-x"
  assert_eq "$CFG_ENV_PREFIX" "myapp · "
  assert_eq "$CFG_ENVIRONMENT" "acme"
  assert_eq "$CFG_SHARED" ".env.shared"
}

test_render_omits_empty_fields() {
  load_libs init
  out="$(init_render op-sa-x "" "" "")"
  assert_contains "$out" "OP_TOKEN=op-sa-x"
  assert_not_contains "$out" "OP_ENV_PREFIX"
  assert_not_contains "$out" "OP_ENVIRONMENT"
  assert_not_contains "$out" "OP_SHARED"
}

test_gitignore_adds_once() {
  load_libs init
  mkdir -p "$HOME/r/sub" && _git -C "$HOME/r" init
  assert_eq "$(init_gitignore_local "$HOME/r/sub")" "added"
  assert_eq "$(init_gitignore_local "$HOME/r/sub")" "present"
  assert_eq "$(grep -c '^\.op\.env\.local$' "$HOME/r/.gitignore")" "1"
}

test_gitignore_append_without_trailing_newline() {
  load_libs init
  mkdir -p "$HOME/r" && _git -C "$HOME/r" init
  printf 'node_modules' >"$HOME/r/.gitignore"
  init_gitignore_local "$HOME/r" >/dev/null
  assert_eq "$(cat "$HOME/r/.gitignore")" "$(printf 'node_modules\n.op.env.local')"
  assert_eq "$(tail -c 1 "$HOME/r/.gitignore" | xxd -p)" "0a"
}

test_gitignore_outside_git_does_nothing() {
  load_libs init
  mkdir -p "$HOME/plain"
  assert_eq "$(init_gitignore_local "$HOME/plain")" ""
  [ ! -e "$HOME/plain/.gitignore" ] || fail ".gitignore created outside git"
}

# Project discovery and .op.env parsing (lib/config.sh).

test_finds_root_from_subdir() {
  load_libs config
  make_project proj 'OP_TOKEN=op-sa-x'
  mkdir -p "$HOME/proj/a/b" && cd "$HOME/proj/a/b"
  run_fn find_project_root
  assert_status 0
  assert_eq "$stdout" "$HOME/proj"
}

test_nearest_op_env_wins() {
  load_libs config
  make_project outer 'OP_TOKEN=op-sa-outer'
  make_project outer/inner 'OP_TOKEN=op-sa-inner'
  mkdir -p "$HOME/outer/inner/x" && cd "$HOME/outer/inner/x"
  run_fn find_project_root
  assert_eq "$stdout" "$HOME/outer/inner"
}

test_stops_at_home() {
  load_libs config
  printf 'OP_TOKEN=op-sa-above\n' >"$SANDBOX/.op.env"
  mkdir -p "$HOME/work" && cd "$HOME/work"
  run_fn find_project_root
  assert_status 1
  assert_eq "$stdout" ""
}

test_parses_quotes_comments_blanks() {
  load_libs config
  make_project p "$(printf '%s\n' '# comment' '' "OP_TOKEN='op-sa-x' # trailing" 'OP_ENV_PREFIX="myapp · "' 'OP_SHARED=.env.shared')"
  load_config "$HOME/p"
  assert_eq "$CFG_TOKEN" "op-sa-x"
  assert_eq "$CFG_ENV_PREFIX" "myapp · "
  assert_eq "$CFG_SHARED" ".env.shared"
  assert_eq "$CFG_ENVIRONMENT" ""
}

test_parse_crlf_and_no_trailing_newline() {
  load_libs config
  mkdir -p "$HOME/p"
  printf 'OP_TOKEN=op-sa-x\r\nOP_ENV_PREFIX="myapp · "\r\nOP_ENVIRONMENT=acme' >"$HOME/p/.op.env"
  load_config "$HOME/p"
  assert_eq "$CFG_TOKEN" "op-sa-x"
  assert_eq "$CFG_ENV_PREFIX" "myapp · "
  assert_eq "$CFG_ENVIRONMENT" "acme"
}

test_local_overrides_per_key() {
  load_libs config
  make_project p "$(printf '%s\n' 'OP_TOKEN=op-sa-x' 'OP_ENVIRONMENT=a')"
  printf 'OP_ENVIRONMENT=b\nOP_ALLOW_DOTENV=1\n' >"$HOME/p/.op.env.local"
  load_config "$HOME/p"
  assert_eq "$CFG_ENVIRONMENT" "b"
  assert_eq "$CFG_TOKEN" "op-sa-x"
  assert_eq "$CFG_ALLOW_DOTENV" "1"
}

test_unknown_key_fails() {
  load_libs config
  make_project p "$(printf '%s\n' 'OP_TOKEN=op-sa-x' 'OP_TYPO=1')"
  run_fn load_config "$HOME/p"
  assert_status 3
  assert_contains "$stderr" "OP_TYPO"
  assert_contains "$stderr" "$HOME/p/.op.env"
}

test_allow_dotenv_rejected_in_committed_file() {
  load_libs config
  make_project p "$(printf '%s\n' 'OP_TOKEN=op-sa-x' 'OP_ALLOW_DOTENV=1')"
  run_fn load_config "$HOME/p"
  assert_status 3
  assert_contains "$stderr" "OP_ALLOW_DOTENV"
}

test_no_code_execution() {
  load_libs config
  make_project p 'OP_TOKEN=$(touch pwned)'
  cd "$HOME/p"
  load_config "$HOME/p"
  assert_eq "$CFG_TOKEN" '$(touch pwned)'
  printf 'OP_TOKEN=x\ntouch pwned2\n' >"$HOME/p/.op.env"
  run_fn load_config "$HOME/p"
  assert_status 3
  [ ! -e "$HOME/p/pwned" ] && [ ! -e "$HOME/p/pwned2" ] || fail "code from .op.env was executed"
}

test_missing_op_token_fails() {
  load_libs config
  make_project p 'OP_ENVIRONMENT=a'
  run_fn load_config "$HOME/p"
  assert_status 3
  assert_contains "$stderr" "OP_TOKEN"
}

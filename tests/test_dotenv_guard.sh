# Dotenv guard (lib/dotenv_guard.sh).

_mk() { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" >"$1"; }

test_detects_env_and_local_variants() {
  load_libs dotenv_guard
  local r="$HOME/p"
  _mk "$r/apps/a/.env" 'A=1'
  _mk "$r/.env.local" 'export B=2'
  _mk "$r/.env.production.local" 'C=3'
  run_fn find_filled_dotenv "$r" ""
  assert_contains "$stdout" "apps/a/.env"
  assert_contains "$stdout" ".env.local"
  assert_contains "$stdout" ".env.production.local"
}

test_ignores_examples_shared_and_pruned() {
  load_libs dotenv_guard
  local r="$HOME/p"
  _mk "$r/.env.example" 'A=1'
  _mk "$r/.env.sample" 'A=1'
  _mk "$r/.env.template" 'A=1'
  _mk "$r/.env.shared" 'A=op://v/i/f'
  _mk "$r/node_modules/x/.env" 'A=1'
  _mk "$r/.git/.env" 'A=1'
  _mk "$r/apps/a/.env.example" 'A=1'
  run_fn find_filled_dotenv "$r" ".env.shared"
  assert_status 0
  assert_eq "$stdout" ""
}

test_ignores_comment_only_file() {
  load_libs dotenv_guard
  _mk "$HOME/p/.env" "$(printf '%s\n' '# just notes' '' '#A=1')"
  run_fn find_filled_dotenv "$HOME/p" ""
  assert_eq "$stdout" ""
}

test_guard_fails_without_flag() {
  load_libs dotenv_guard
  _mk "$HOME/p/apps/a/.env" 'A=1'
  run_fn dotenv_guard "$HOME/p" "" ""
  assert_status 5
  assert_contains "$stderr" "apps/a/.env"
  assert_contains "$stderr" "OP_ALLOW_DOTENV=1"
}

test_guard_warns_with_flag() {
  load_libs dotenv_guard
  _mk "$HOME/p/apps/a/.env" 'A=1'
  run_fn dotenv_guard "$HOME/p" "" "1"
  assert_status 0
  assert_eq "$(printf '%s\n' "$stderr" | grep -c .)" "1"
}

test_guard_passes_when_clean() {
  load_libs dotenv_guard
  mkdir -p "$HOME/p"
  run_fn dotenv_guard "$HOME/p" "" ""
  assert_status 0
  assert_eq "$stderr" ""
}

test_unreadable_dir_does_not_kill_guard() {
  load_libs dotenv_guard
  mkdir -p "$HOME/p/locked" "$HOME/p/apps"
  printf 'A=1\n' >"$HOME/p/apps/.env"
  chmod 000 "$HOME/p/locked"
  set -o pipefail # as in bin/opx
  run_fn find_filled_dotenv "$HOME/p" ""
  chmod 755 "$HOME/p/locked"
  assert_status 0
  assert_eq "$stdout" "apps/.env"
}

test_nested_project_files_ignored() {
  load_libs dotenv_guard
  mkdir -p "$HOME/p/child"
  printf 'OP_TOKEN=x\n' >"$HOME/p/.op.env"
  printf 'OP_TOKEN=y\n' >"$HOME/p/child/.op.env"
  printf 'A=1\n' >"$HOME/p/child/.env"
  printf 'B=1\n' >"$HOME/p/.env.local"
  run_fn find_filled_dotenv "$HOME/p" ""
  assert_eq "$stdout" ".env.local"
  run_fn find_filled_dotenv "$HOME/p/child" ""
  assert_eq "$stdout" ".env"
}

test_symlinked_env_detected() {
  load_libs dotenv_guard
  mkdir -p "$HOME/p/apps" "$HOME/elsewhere"
  printf 'A=1\n' >"$HOME/elsewhere/acme.env"
  ln -s "$HOME/elsewhere/acme.env" "$HOME/p/apps/.env"
  ln -s "$HOME/elsewhere/missing.env" "$HOME/p/.env.local"
  run_fn find_filled_dotenv "$HOME/p" ""
  assert_eq "$stdout" "apps/.env"
}

# Shared helpers for opx. Sourced, never executed.

EX_USAGE=2
EX_CONFIG=3
EX_TOKEN=4
EX_DOTENV=5
EX_ENV=6
EX_DEP=7

# die <exit-code> <message...>
die() {
  local code="$1"
  shift
  printf 'opx: %s\n' "$*" >&2
  exit "$code"
}

# notice <message...>
notice() {
  printf 'opx: %s\n' "$*" >&2
}

require_deps() {
  local dep
  for dep in op jq security pbpaste pbcopy; do
    command -v "$dep" >/dev/null 2>&1 || die "$EX_DEP" "required command not found: $dep"
  done
}

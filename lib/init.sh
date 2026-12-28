# Helpers for `opx init`: build a .op.env file and keep .op.env.local out of git. Sourced.

# init_default_token <dir>: op-sa-<folder name as a lowercase slug>.
init_default_token() {
  local slug
  slug="$(basename "$1" | tr '[:upper:]' '[:lower:]' | sed -e 's/[^a-z0-9-]/-/g' -e 's/--*/-/g' -e 's/^-//' -e 's/-$//')"
  printf 'op-sa-%s\n' "${slug:-project}"
}

# init_quote <value>: the value as written in .op.env; bare when safe, else double-quoted.
# Returns 1 for values the parser cannot represent (a double quote or a newline).
init_quote() {
  case "$1" in
    *'"'*|*'
'*) return 1 ;;
  esac
  if printf '%s' "$1" | grep -Eq '^[A-Za-z0-9_./:@-]+$'; then
    printf '%s\n' "$1"
  else
    printf '"%s"\n' "$1"
  fi
}

# init_render <token> <prefix> <environment> <shared>: the whole .op.env, empty fields omitted.
init_render() {
  local token="$1" prefix="$2" environment="$3" shared="$4" v
  printf '%s\n' \
    "# opx: run commands with this project's 1Password secrets." \
    "# Names only, no secrets; commit this file. Personal overrides go in .op.env.local." \
    ""
  v="$(init_quote "$token")" || return 1
  printf '# Keychain entry holding this project'"'"'s service account token (opx token set)\nOP_TOKEN=%s\n' "$v"
  if [ -n "$prefix" ]; then
    v="$(init_quote "$prefix")" || return 1
    printf '\n# Prepended to short Environment names: --env acme means "%sacme"\nOP_ENV_PREFIX=%s\n' "$prefix" "$v"
  fi
  if [ -n "$environment" ]; then
    v="$(init_quote "$environment")" || return 1
    printf '\n# Default Environment\nOP_ENVIRONMENT=%s\n' "$v"
  fi
  if [ -n "$shared" ]; then
    v="$(init_quote "$shared")" || return 1
    printf '\n# Shared op:// references, relative to this file\nOP_SHARED=%s\n' "$v"
  fi
}

# init_gitignore_local <dir>: inside a git work tree, make sure the repo root .gitignore lists
# .op.env.local. Prints "added" or "present"; prints nothing outside git.
init_gitignore_local() {
  local top file
  top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" || return 0
  file="$top/.gitignore"
  if [ -f "$file" ] && grep -qx '\.op\.env\.local' "$file"; then
    echo present
    return 0
  fi
  if [ -s "$file" ] && [ "$(tail -c 1 "$file" | xxd -p)" != "0a" ]; then
    printf '\n' >>"$file"
  fi
  printf '.op.env.local\n' >>"$file"
  echo added
}

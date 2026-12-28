# Project tokens in the macOS Keychain, bound to the project root. Sourced, never executed.
# Entry: generic password, account $USER, service <OP_TOKEN>, comment "opx-root:<root>".

OPX_ROOT_TAG="opx-root:"

# project_identity <root>: what a token is bound to. Inside a git repository this is the shared
# git directory plus the project's path within the checkout, so every worktree of the same repo
# matches while a nested project or another clone does not. Outside git it is the folder itself.
project_identity() {
  local root="$1" common top rel
  if common="$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" &&
    top="$(git -C "$root" rev-parse --show-toplevel 2>/dev/null)"; then
    common="$(cd "$common" && pwd -P)"
    top="$(cd "$top" && pwd -P)"
    rel="${root#"$top"}"
    printf 'git:%s%s\n' "$common" "${rel:+:$rel}"
    return 0
  fi
  printf '%s\n' "$root"
}

# token_read <service>: print the token; return 1 when there is no entry.
token_read() {
  local t
  t="$(security find-generic-password -a "$USER" -s "$1" -w 2>/dev/null)" || return 1
  [ -n "$t" ] || return 1
  printf '%s\n' "$t"
}

# token_bound_root <service>: print the project root recorded in the entry's comment, or nothing.
token_bound_root() {
  local attrs line comment
  attrs="$(security find-generic-password -a "$USER" -s "$1" 2>/dev/null)" || return 0
  line="$(printf '%s\n' "$attrs" | grep '"icmt"<blob>=' | head -1)" || return 0
  case "$line" in
    *'"icmt"<blob>=0x'*)
      # non-ASCII comments are printed as hex
      comment="${line#*\"icmt\"<blob>=0x}"
      comment="${comment%%[!0-9A-Fa-f]*}"
      comment="$(printf '%s' "$comment" | xxd -r -p)" ;;
    *'"icmt"<blob>="'*)
      comment="${line#*\"icmt\"<blob>=\"}"
      comment="${comment%\"}" ;;
    *) return 0 ;;
  esac
  case "$comment" in
    "$OPX_ROOT_TAG"*) printf '%s\n' "${comment#"$OPX_ROOT_TAG"}" ;;
  esac
}

# token_store <service> <root> <token>
token_store() {
  security add-generic-password -U -a "$USER" -s "$1" -w "$3" -j "${OPX_ROOT_TAG}$2" >/dev/null
}

# token_remove <service>
token_remove() {
  security delete-generic-password -a "$USER" -s "$1" >/dev/null 2>&1
}

# token_validate <raw>: print the token with all whitespace removed; return 1 if it is not a
# service account token (ops_ prefix, at least 200 characters).
token_validate() {
  local t
  t="$(printf '%s' "$1" | tr -d '[:space:]')"
  case "$t" in ops_*) ;; *) return 1 ;; esac
  [ "${#t}" -ge 200 ] || return 1
  printf '%s\n' "$t"
}

# token_require <service> <root>: print the token, or die when it is missing or bound elsewhere.
token_require() {
  local service="$1" root="$2" token bound
  token="$(token_read "$service")" ||
    die "$EX_TOKEN" "no token stored for this project (Keychain entry '$service'). Copy the project's service account token and run: opx token set"
  bound="$(token_bound_root "$service")"
  if [ -z "$bound" ]; then
    die "$EX_TOKEN" "Keychain entry '$service' is not bound to a project folder. Run 'opx token set' in $root"
  fi
  if [ "$bound" != "$root" ]; then
    die "$EX_TOKEN" "Keychain entry '$service' belongs to $bound, not $root. If this project moved, run 'opx token set' here; otherwise check OP_TOKEN in $root/.op.env"
  fi
  printf '%s\n' "$token"
}

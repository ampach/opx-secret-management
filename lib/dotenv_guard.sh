# Refuse to run when filled dotenv files could leak stale values into a command. Sourced.

# _find_under <root> <find-expression...>: find, pruning node_modules and .git; unreadable
# directories are skipped instead of failing the scan.
_find_under() {
  local root="$1"
  shift
  { find "$root" \( -name node_modules -o -name .git \) -prune -o "$@" -print 2>/dev/null || true; } | LC_ALL=C sort
}

# _inside_any <path> <newline-separated folder prefixes ending in />: true if path is under one.
_inside_any() {
  local n old_ifs="$IFS"
  IFS='
'
  for n in $2; do
    case "$1" in "$n"*) IFS="$old_ifs"; return 0 ;; esac
  done
  IFS="$old_ifs"
  return 1
}

# find_filled_dotenv <root> <shared_rel>: print dotenv files under root that define at least one
# variable, relative to root. Skips *.example/*.sample/*.template, the OP_SHARED file,
# node_modules, .git, and anything inside a nested project (a folder with its own .op.env, such
# as a worktree or a sub-project). Symlinked files count; dangling links don't.
find_filled_dotenv() {
  local root="$1" shared="$2" path rel base nested
  nested="$(_find_under "$root" -mindepth 2 -name .op.env | sed 's#/\.op\.env$#/#')"
  _find_under "$root" \( -type f -o -type l \) -name '.env*' |
    while IFS= read -r path; do
      rel="${path#"$root"/}"
      base="${path##*/}"
      case "$base" in
        *.example|*.sample|*.template) continue ;;
      esac
      [ -n "$shared" ] && [ "$rel" = "$shared" ] && continue
      [ -f "$path" ] || continue
      _inside_any "$path" "$nested" && continue
      if grep -Eq '^[[:space:]]*(export[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=' "$path" 2>/dev/null; then
        printf '%s\n' "$rel"
      fi
    done
}

# dotenv_guard <root> <shared_rel> <allow>: die when filled dotenv files exist, unless allow=1.
dotenv_guard() {
  local root="$1" shared="$2" allow="$3" files
  files="$(find_filled_dotenv "$root" "$shared")"
  [ -n "$files" ] || return 0
  if [ "$allow" = 1 ]; then
    notice "warning: dotenv files present and allowed by OP_ALLOW_DOTENV: $(printf '%s' "$files" | tr '\n' ' ')"
    return 0
  fi
  die "$EX_DOTENV" "filled dotenv files found in $root; they can fill in values the Environment does not set:
$(printf '%s\n' "$files" | sed 's/^/  /')
Move them out of the project, or set OP_ALLOW_DOTENV=1 in .op.env.local to run anyway."
}

# 1Password Environments: listing and name -> id resolution. Sourced, never executed.
# Callers must export OP_SERVICE_ACCOUNT_TOKEN for the project before calling these.

# env_full_name <prefix> <name>: prepend the prefix unless the name already starts with it.
env_full_name() {
  case "$2" in
    "$1"*) printf '%s\n' "$2" ;;
    *) printf '%s%s\n' "$1" "$2" ;;
  esac
}

# env_list_json: Environments visible to the token, as JSON.
env_list_json() {
  local json
  json="$(op environment list --format json)" ||
    die "$EX_DEP" "could not list 1Password Environments (see the op error above)"
  printf '%s\n' "$json"
}

# env_names_stripped <prefix>: names starting with prefix, prefix removed, sorted and unique.
env_names_stripped() {
  local json
  json="$(env_list_json)" || exit $?
  printf '%s\n' "$json" | jq -r --arg p "$1" '.[] | .name | select(startswith($p)) | ltrimstr($p)' | LC_ALL=C sort -u
}

# env_resolve_id <prefix> <name>: id of the single Environment with that (full) name.
env_resolve_id() {
  local prefix="$1" full json ids count
  full="$(env_full_name "$prefix" "$2")"
  json="$(env_list_json)" || exit $?
  ids="$(printf '%s\n' "$json" | jq -r --arg n "$full" '.[] | select(.name == $n) | .id')"
  count="$(printf '%s' "$ids" | grep -c . || true)"
  if [ "$count" -eq 1 ]; then
    printf '%s\n' "$ids"
    return 0
  fi
  local available
  available="$(printf '%s\n' "$json" | jq -r --arg p "$prefix" '.[] | .name | select(startswith($p)) | ltrimstr($p)' | LC_ALL=C sort -u | sed 's/^/  /')"
  if [ "$count" -eq 0 ]; then
    die "$EX_ENV" "no 1Password Environment named \"$full\" is visible to this project's token. Available:
${available:-  (none)}"
  fi
  die "$EX_ENV" "$count Environments are named \"$full\"; rename the duplicates in 1Password"
}

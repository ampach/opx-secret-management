# Project discovery and .op.env / .op.env.local parsing. Sourced, never executed.
# Files are read as KEY=value lines; nothing in them is ever evaluated.

# find_project_root: print the directory of the nearest .op.env from $PWD upwards,
# stopping after $HOME or /. Returns 1 when there is none.
find_project_root() {
  local dir home
  dir="$(pwd -P)"
  home="$(cd "$HOME" 2>/dev/null && pwd -P || printf '%s' "$HOME")"
  while :; do
    if [ -f "$dir/.op.env" ]; then
      printf '%s\n' "$dir"
      return 0
    fi
    if [ "$dir" = "$home" ] || [ "$dir" = "/" ]; then
      return 1
    fi
    dir="$(dirname "$dir")"
  done
}

# _cfg_value <raw>: strip an unquoted trailing comment, surrounding whitespace and one pair of quotes.
_cfg_value() {
  local v="$1" q
  # leading whitespace
  v="${v#"${v%%[![:space:]]*}"}"
  q="${v:0:1}"
  if [ "$q" = '"' ] || [ "$q" = "'" ]; then
    local rest="${v:1}"
    case "$rest" in
      *"$q"*) printf '%s' "${rest%%"$q"*}"; return 0 ;;
      *) return 1 ;; # unterminated quote
    esac
  fi
  # unquoted: cut at " #" and trim trailing whitespace
  case "$v" in *" #"*) v="${v%% #*}" ;; esac
  v="${v%"${v##*[![:space:]]}"}"
  printf '%s' "$v"
}

# _cfg_parse_file <file> <is_local 0|1>: set CFG_* globals from one file.
_cfg_parse_file() {
  local file="$1" is_local="$2" line key raw value n=0
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    line="${line%$'\r'}"
    # skip blank and comment lines
    case "${line#"${line%%[![:space:]]*}"}" in
      ''|'#'*) continue ;;
    esac
    case "$line" in
      [A-Z_]*=*) ;;
      *) die "$EX_CONFIG" "$file:$n: expected KEY=value, got: $line" ;;
    esac
    key="${line%%=*}"
    raw="${line#*=}"
    case "$key" in
      *[!A-Z_]*) die "$EX_CONFIG" "$file:$n: invalid key: $key" ;;
    esac
    value="$(_cfg_value "$raw")" || die "$EX_CONFIG" "$file:$n: unterminated quote"
    case "$key" in
      OP_TOKEN) CFG_TOKEN="$value" ;;
      OP_ENV_PREFIX) CFG_ENV_PREFIX="$value" ;;
      OP_ENVIRONMENT) CFG_ENVIRONMENT="$value" ;;
      OP_SHARED) CFG_SHARED="$value" ;;
      OP_ALLOW_DOTENV)
        [ "$is_local" = 1 ] || die "$EX_CONFIG" "$file:$n: OP_ALLOW_DOTENV is only allowed in .op.env.local"
        case "$value" in 1|true|yes) CFG_ALLOW_DOTENV=1 ;; *) CFG_ALLOW_DOTENV="" ;; esac ;;
      *) die "$EX_CONFIG" "$file:$n: unknown key: $key" ;;
    esac
  done <"$file"
}

# load_config <root>: set CFG_TOKEN, CFG_ENV_PREFIX, CFG_ENVIRONMENT, CFG_SHARED, CFG_ALLOW_DOTENV.
load_config() {
  local root="$1"
  CFG_TOKEN="" CFG_ENV_PREFIX="" CFG_ENVIRONMENT="" CFG_SHARED="" CFG_ALLOW_DOTENV=""
  _cfg_parse_file "$root/.op.env" 0
  _cfg_parse_file "$root/.op.env.local" 1
  [ -n "$CFG_TOKEN" ] || die "$EX_CONFIG" "$root/.op.env: OP_TOKEN is required"
}

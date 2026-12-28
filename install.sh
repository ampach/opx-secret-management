#!/bin/bash
# Install opx: symlink bin/opx into a folder on PATH (default ~/.local/bin).
# Re-run after moving the clone; `git pull` in the clone updates opx in place.
set -euo pipefail

prefix="$HOME/.local/bin"
while [ $# -gt 0 ]; do
  case "$1" in
    --prefix) prefix="$2"; shift 2 ;;
    -h|--help) echo "usage: ./install.sh [--prefix <dir>]"; exit 0 ;;
    *) echo "install.sh: unknown option $1" >&2; exit 2 ;;
  esac
done

repo="$(cd "$(dirname "$0")" && pwd -P)"
target="$repo/bin/opx"
link="$prefix/opx"

fail() { echo "install.sh: $*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "opx supports macOS only"
for dep in op jq security pbpaste pbcopy; do
  command -v "$dep" >/dev/null 2>&1 || fail "missing $dep (install with: brew install 1password-cli jq)"
done

# 1Password CLI 2.44 or newer is needed for Environments.
version="$(op --version 2>/dev/null || true)"
major="${version%%.*}"; rest="${version#*.}"; minor="${rest%%.*}"
case "$major$minor" in *[!0-9]*|"") fail "could not read the 1Password CLI version (got '$version')" ;; esac
if [ "$major" -lt 2 ] || { [ "$major" -eq 2 ] && [ "$minor" -lt 44 ]; }; then
  fail "1Password CLI $version is too old; 2.44 or newer is required (brew upgrade 1password-cli)"
fi

mkdir -p "$prefix"
if [ -e "$link" ] && [ ! -L "$link" ]; then
  fail "$link exists and is not a symlink; remove it first"
fi
ln -sfn "$target" "$link"
chmod +x "$target"
echo "installed: $link -> $target"
"$link" --version

case ":$PATH:" in
  *":$prefix:"*) ;;
  *) echo "warning: $prefix is not on your PATH; add it to ~/.zshrc: export PATH=\"$prefix:\$PATH\"" ;;
esac

cat <<'MSG'

Claude Code integration (optional): in Claude Code run
  /plugin marketplace add ampach/opx-secret-management
  /plugin install opx@opx-secret-management
Other agents: paste snippets/AGENTS.snippet.md into the project's AGENTS.md.
MSG

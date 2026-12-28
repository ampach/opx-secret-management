#!/bin/bash
# Runs every test_* function in tests/test_*.sh, each in its own subshell and sandbox.
# Usage: bash tests/run.sh [file-filter]
set -u
TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
pass=0
failed=0
for file in "$TESTS_DIR"/test_*.sh; do
  [ -e "$file" ] || continue
  case "$file" in *"${1:-}"*) ;; *) continue ;; esac
  names="$(bash -c "source '$TESTS_DIR/helpers.sh'; source '$file'; declare -F" | awk '{print $3}' | grep '^test_' || true)"
  for name in $names; do
    # Not inside an `if`: bash disables `set -e` in every command nested in an if-condition.
    (
      source "$TESTS_DIR/helpers.sh"
      source "$file"
      setup_sandbox
      ( set -e; "$name" )
      rc=$?
      teardown_sandbox
      exit $rc
    )
    if [ $? -eq 0 ]; then
      printf 'PASS %s\n' "$name"
      pass=$((pass + 1))
    else
      printf 'FAIL %s (%s)\n' "$name" "$(basename "$file")"
      failed=$((failed + 1))
    fi
  done
done
printf '%d passed, %d failed\n' "$pass" "$failed"
[ "$failed" -eq 0 ]

#!/usr/bin/env bash
set -euo pipefail

script_tools=$1
plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

bash_alone=$tmp/bash-alone
mkdir -p "$bash_alone"
ln -s "$(command -v bash)" "$bash_alone/bash"

command=$(jq -r '.hooks.SessionStart[].hooks[].command' "$plugin_root/hooks/hooks.json")

run_hook() {
  code=0
  out=$(env -i PATH="$bash_alone:$script_tools" HOME="$tmp" CLAUDE_PLUGIN_ROOT="$plugin_root" \
    "$bash_alone/bash" -c "$command" 2>"$tmp/stderr" <<<'{"hook_event_name":"SessionStart","source":"startup"}') || code=$?
  err=$(<"$tmp/stderr")
}

check() {
  local label=$1
  shift
  if "$@"; then
    echo "ok: $label"
  else
    echo "FAIL: $label"
    failures=$((failures + 1))
  fi
}

equals() {
  [[ "$1" == "$2" ]] || {
    echo "  expected: $2"
    echo "  actual:   $1"
    return 1
  }
}

run_hook
check "a session start: exits 0" equals "$code" 0
check "a session start: prints nothing on standard error" equals "$err" ""
check "a session start: prints hooks/session-start.txt, which Claude Code adds to the context" \
  equals "$out" "$(<"$plugin_root/hooks/session-start.txt")"

if ((failures > 0)); then
  echo "conventions hooks tests: $failures failure(s)" >&2
  exit 1
fi
echo "conventions hooks tests: ok"

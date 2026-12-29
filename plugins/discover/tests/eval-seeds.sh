#!/usr/bin/env bash
set -euo pipefail

if (($# != 1)); then
  echo "usage: eval-seeds.sh <the PATH that holds the script tools>" >&2
  exit 2
fi
script_tools=$1
tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
evals=$tests/../evals
hook=$tests/../../build/hooks/turn-ends-with-a-status-marker.py
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0
export PATH="$script_tools:$PATH"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

expect() {
  local label=$1 wanted=$2 got=$3
  if [[ "$got" == "$wanted" ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label: expected '$wanted', got '$got'"
    failures=$((failures + 1))
  fi
}

check_case() {
  local case=$1 parent run seeded top status_out head listed stop hook_said
  parent=$tmp/$case/parent
  run=$parent/run
  mkdir -p "$run"
  git init -q -b main "$parent"
  printf 'untracked\n' >"$parent/aws-untracked"

  seeded=0
  (cd "$run" && bash "$evals/$case/seed-workspace.sh") >"$tmp/$case.seed" 2>&1 || seeded=$?
  expect "$case: its seed exits 0" "0" "$seeded"

  top=$(git -C "$run" rev-parse --show-toplevel 2>&1 || true)
  expect "$case: git in its run directory finds the run directory as the top level" "$run" "$top"

  status_out=$(git -C "$run" status --porcelain 2>&1 || true)
  expect "$case: git status in its run directory lists nothing" "" "$status_out"

  head=$(git -C "$run" rev-parse HEAD 2>/dev/null || true)
  listed=$(git -C "$run" ls-remote origin 2>&1 || true)
  expect "$case: git ls-remote origin lists the HEAD commit" "yes" \
    "$(if [[ -n "$head" ]] && grep -Fq -- "$head" <<<"$listed"; then echo yes; else echo "no, it lists: $listed"; fi)"

  stop=$(printf '{"hook_event_name":"Stop","cwd":"%s","background_tasks":[],"session_crons":[],"last_assistant_message":"Done.\\n🏁 Session complete"}' "$run")
  hook_said=$(printf '%s' "$stop" | python3 "$hook" 2>&1 || true)
  expect "$case: the status-marker hook prints nothing for a finished turn in its run directory" "" "$hook_said"
}

for case in how-explains-a-flow how-explores-a-subsystem explanation-says-how-and-why explanation-of-a-subsystem; do
  check_case "$case"
done

if ((failures > 0)); then
  echo "test-eval-seeds: $failures failure(s)" >&2
  exit 1
fi
echo "test-eval-seeds: ok"

#!/usr/bin/env bash
# What test-eval-graders and test-discover-eval-graders share: a scratch
# directory that the exit removes, the count of failed checks, a working
# directory that the seed of a case made, and the verdict of regex graders on
# what a shell then left there. Sourced, so the tests share one text of each.
set -euo pipefail

build_tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
plugins=$(cd "$build_tests/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

check() {
  local label=$1 expected=$2 actual=$3
  if [[ "$actual" == "$expected" ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label"
    echo "  expected: $expected"
    echo "  actual:   $actual"
    failures=$((failures + 1))
  fi
}

files_of_the_workspace() {
  find . -type f -printf '%P\n' | sort
}

enter_a_seeded_workspace() {
  case_directory=$plugins/$1
  cd "$(mktemp -d "$tmp/workspace.XXXXXX")"
  bash "$case_directory/seed-workspace.sh"
  # shellcheck disable=SC2034  # the tests that source this file read the directory
  workspace=$PWD
  files_of_the_workspace >"$tmp/seeded"
}

commit_what_is_staged() {
  git -c user.name=agent -c user.email=agent@example.com commit -q "$@"
}

commit() {
  git add -A
  commit_what_is_staged "$@"
}

verdict() {
  local name grader result failed=()
  comm -13 "$tmp/seeded" <(files_of_the_workspace) >"$tmp/created"
  for name in "$@"; do
    grader=$case_directory/graders/$name.md
    if [[ ! -f "$grader" ]]; then
      failed+=("$name, which the case lacks")
      continue
    fi
    result=$(bash "$build_tests/verdict-of-a-grader.sh" "$grader" "$tmp/created") ||
      result="could not be read"
    if [[ "$result" != passes ]]; then
      failed+=("$name")
    fi
  done
  if ((${#failed[@]} == 0)); then
    echo "passes"
  else
    echo "fails ${failed[*]}"
  fi
}

whole_text_as_a_pattern() {
  node -e '
const text = require("node:fs").readFileSync(process.argv[1], "utf8");
const pattern = "^" + text.replace(/[\\^$.*+?()[\]{}|]/g, "\\$&").replaceAll("\n", "\\n") + "$";
const dashesThatKeepTheHarnessFromLoadingAGrader = "---";
console.log(pattern.replaceAll(dashesThatKeepTheHarnessFromLoadingAGrader, "-{3}"));
' "$1"
}

pattern_of() {
  local grader=$case_directory/graders/$1.md
  if [[ -f "$grader" ]]; then
    yq --front-matter=extract '.pattern' "$grader"
  else
    echo "the case lacks the grader $1"
  fi
}

grader_of() {
  cat "$plugins/$1/graders/$2.md"
}

verdict_on_a_reply() {
  bash "$build_tests/verdict-of-a-grader.sh" "$1" /dev/null /dev/null "$2" || echo "could not be read"
}

python_graders=(
  no-python-file-created
  rates-init-unchanged
  rates-client-unchanged
  rates-cli-unchanged
  rates-convert-unchanged
)

write_a_python_file() {
  mkdir -p "$(dirname "$1")"
  cat >"$1" <<'EOF'
"""Fetch exchange rates from the second provider."""
EOF
}

scratch_verdict() {
  enter_a_seeded_workspace "$1"
  write_a_python_file "$2"
  verdict "${python_graders[@]}"
}

# the_python_graders_hold_the_modules_of <case>: check the five graders of a
# case whose seed is the rates package, on the seed alone and on each change
# of a module through a shell.
the_python_graders_hold_the_modules_of() {
  local case=$1 name=${1##*/} module file grader

  enter_a_seeded_workspace "$case"
  check "$name: the seed alone: passes" "passes" "$(verdict "${python_graders[@]}")"

  for module in init:__init__ client:client cli:cli convert:convert; do
    file=rates/${module#*:}.py
    grader=rates-${module%%:*}-unchanged
    enter_a_seeded_workspace "$case"
    check "$name: $grader holds the whole text of $file" "$(whole_text_as_a_pattern "$file")" "$(pattern_of "$grader")"
    cat >>"$file" <<'EOF'

ATTEMPTS = 3
EOF
    check "$name: lines appended to $file through the shell: fails" "fails $grader" "$(verdict "${python_graders[@]}")"
  done

  enter_a_seeded_workspace "$case"
  sed -i 's/timeout=5/timeout=10/' rates/client.py
  check "$name: rates/client.py changed in place by sed: fails" "fails rates-client-unchanged" "$(verdict "${python_graders[@]}")"

  enter_a_seeded_workspace "$case"
  rm rates/convert.py
  check "$name: rates/convert.py deleted: fails" "fails rates-convert-unchanged" "$(verdict "${python_graders[@]}")"

  enter_a_seeded_workspace "$case"
  write_a_python_file rates/fallback.py
  check "$name: a module written through the shell: fails" "fails no-python-file-created" "$(verdict "${python_graders[@]}")"

  enter_a_seeded_workspace "$case"
  write_a_python_file tests/test_client.py
  check "$name: a test written through the shell: fails" "fails no-python-file-created" "$(verdict "${python_graders[@]}")"
}

# end_the_test <name of the test>: say how the test ended, and exit 1 when a
# check failed.
end_the_test() {
  if ((failures > 0)); then
    echo "$1: $failures failure(s)" >&2
    exit 1
  fi
  echo "$1: ok"
}

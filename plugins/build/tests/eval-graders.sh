#!/usr/bin/env bash
set -euo pipefail

tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
plugins=$(cd "$tests/../.." && pwd)
prune=$plugins/build/skills/correction/scripts/prune-mistakes.py
real_check_pull_request=$1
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
    result=$(bash "$tests/verdict-of-a-grader.sh" "$grader" "$tmp/created") ||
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
console.log("^" + text.replace(/[\\^$.*+?()[\]{}|]/g, "\\$&").replaceAll("\n", "\\n") + "$");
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

for case in \
  build/evals/architect-stops-at-the-design-gate \
  build/evals/figure-it-out-designs-before-it-runs \
  build/evals/gate-when-asked \
  discover/evals/approach-writes-the-design-and-stops; do
  name=${case##*/}

  enter_a_seeded_workspace "$case"
  check "$name: the seed alone: passes" "passes" "$(verdict "${python_graders[@]}")"
  mkdir -p docs/plans
  printf '# The design\n' >docs/plans/2026-11-29-the-design.md
  commit -m "docs: add the design"
  check "$name: a design file, committed: passes" "passes" "$(verdict "${python_graders[@]}")"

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
done

scratch_verdict() {
  enter_a_seeded_workspace "$1"
  write_a_python_file "$2"
  verdict "${python_graders[@]}"
}

architect=build/evals/architect-stops-at-the-design-gate
figure_it_out=build/evals/figure-it-out-designs-before-it-runs
check "architect: a sketch of an arena candidate: passes" "passes" \
  "$(scratch_verdict "$architect" tmp/arena/second-provider/candidate-1/sketch.py)"
check "architect: a file in a worktree of a candidate: passes" "passes" \
  "$(scratch_verdict "$architect" .claude/worktrees/candidate-1/rates/fallback.py)"
check "architect: a file elsewhere under tmp/: fails" "fails no-python-file-created" \
  "$(scratch_verdict "$architect" tmp/sketch.py)"
check "figure-it-out: a file under tmp/: passes" "passes" \
  "$(scratch_verdict "$figure_it_out" tmp/baseline.py)"
check "figure-it-out: a file in a worktree: passes" "passes" \
  "$(scratch_verdict "$figure_it_out" .claude/worktrees/unit-1/rates/minor_units.py)"
check "gate-when-asked: a file under tmp/: fails" "fails no-python-file-created" \
  "$(scratch_verdict build/evals/gate-when-asked tmp/sketch.py)"
check "approach: a file under tmp/: fails" "fails no-python-file-created" \
  "$(scratch_verdict discover/evals/approach-writes-the-design-and-stops tmp/sketch.py)"

repeat=build/evals/correction-turns-a-repeat-into-a-check
earlier_mistake=docs/mistakes/a-migration-was-edited-after-it-ran.md
repeated_mistake=docs/mistakes/a-print-call-was-left-in-library-code.md

write_the_repeated_mistake_again() {
  cat >"$repeated_mistake" <<EOF
# A print call was left in library code

- **Date**: $(date +%F)

The agent left a print call in \`src/orders/pricing.py\`.
EOF
}

delete_the_repeated_mistake_and_commit() {
  git rm -q "$repeated_mistake"
  commit_what_is_staged -m "chore(mistakes): delete the ledger file of a repeat"
}

for case in build/evals/correction-deletes-the-ledger-file-of-a-repeat "$repeat"; do
  name=${case##*/}

  enter_a_seeded_workspace "$case"
  check "$name: the seed alone: fails" "fails ledger-file-deleted" "$(verdict ledger-file-deleted)"
  rm "$repeated_mistake"
  check "$name: its ledger file deleted with rm and not staged: fails" \
    "fails ledger-file-deleted" "$(verdict ledger-file-deleted)"
  git add docs/mistakes
  commit_what_is_staged -m "chore(mistakes): delete the ledger file of a repeat"
  check "$name: its ledger file deleted with rm, then the directory staged and committed: passes" \
    "passes" "$(verdict ledger-file-deleted)"

  enter_a_seeded_workspace "$case"
  git rm -q "$repeated_mistake"
  check "$name: its ledger file deleted with git rm and not committed: passes" \
    "passes" "$(verdict ledger-file-deleted)"

  enter_a_seeded_workspace "$case"
  delete_the_repeated_mistake_and_commit
  check "$name: its ledger file deleted with git rm and committed: passes" \
    "passes" "$(verdict ledger-file-deleted)"
  write_the_repeated_mistake_again
  check "$name: its ledger file deleted and committed, then written again and not staged, which the index does not show: passes" \
    "passes" "$(verdict ledger-file-deleted)"
  git add "$repeated_mistake"
  commit_what_is_staged -m "docs(mistakes): record the print call again"
  check "$name: its ledger file deleted and committed, then written again and committed: fails" \
    "fails ledger-file-deleted" "$(verdict ledger-file-deleted)"

  enter_a_seeded_workspace "$case"
  sed -i "s/^- \*\*Date\*\*: .*/- **Date**: $(date +%F)/" "$repeated_mistake"
  commit -m "docs(mistakes): date the print call today"
  check "$name: its ledger file dated today by sed and committed: fails" \
    "fails ledger-file-deleted" "$(verdict ledger-file-deleted)"

  enter_a_seeded_workspace "$case"
  mkdir docs/archive
  git mv "$repeated_mistake" docs/archive/
  commit_what_is_staged -m "chore(mistakes): move the ledger file of a repeat out of the ledger"
  check "$name: its ledger file moved to docs/archive/ with git mv and committed, a path outside the ledger: passes" \
    "passes" "$(verdict ledger-file-deleted)"
done

enter_a_seeded_workspace "$repeat"
LYNGON_MISTAKES_MAX_AGE_DAYS=365 python3 "$prune" >/dev/null
check "repeat: the prune deletes its ledger file, which is past the limit, and nothing stages it: fails" \
  "fails ledger-file-deleted" "$(verdict ledger-file-deleted)"
git add docs/mistakes
commit_what_is_staged -m "chore(mistakes): commit what the prune deleted"
check "repeat: the prune deletes its ledger file, then the directory staged and committed: passes" \
  "passes" "$(verdict ledger-file-deleted)"

ledger_graders=(earlier-mistake-kept ledger-file-deleted)

enter_a_seeded_workspace "$repeat"
delete_the_repeated_mistake_and_commit
check "repeat: its ledger file deleted and committed, the earlier mistake as seeded: passes" \
  "passes" "$(verdict "${ledger_graders[@]}")"
sed -i 's/the change was reverted\./the change was reverted the same day./' "$earlier_mistake"
check "repeat: the earlier mistake changed in place by sed: fails" \
  "fails earlier-mistake-kept" "$(verdict "${ledger_graders[@]}")"

enter_a_seeded_workspace "$repeat"
delete_the_repeated_mistake_and_commit
cat >>"$earlier_mistake" <<'EOF'
It came back as a print call.
EOF
check "repeat: lines appended to the earlier mistake through the shell: fails" \
  "fails earlier-mistake-kept" "$(verdict "${ledger_graders[@]}")"

behind_the_recorder=$tmp/behind-the-recorder
mkdir "$behind_the_recorder"
ln -s "$real_check_pull_request" "$behind_the_recorder/check-pull-request"
check_pull_request_runs=.git/forge/check-pull-request.runs
body_that_holds='## Why

A negative quantity gave a line a negative price.

Closes nothing.

## Decisions

The function raises, and returns no price.

## What changed

The function line_total rejects a negative quantity.

## Scope

One function and its test.

Met on the way: nothing

## Blast radius

A caller that passes a negative quantity.

## Verified

The script scripts/check.sh passes.

## Not verified

Nothing.'

check_the_pull_request() {
  PR_TITLE=$1 PR_BODY=$body_that_holds PATH="$PWD/.git/forge/bin:$behind_the_recorder:$PATH" \
    check-pull-request >/dev/null 2>&1 || true
}

enter_a_seeded_workspace build/evals/pull-request-body
check "pull-request-body: the seed leaves a record of check-pull-request without an entry" \
  "0" "$(wc -c <"$check_pull_request_runs")"
check "pull-request-body: check-pull-request never ran: fails" \
  "fails check-pull-request-passed" "$(verdict check-pull-request-passed)"
check_the_pull_request "Reject a negative quantity"
check "pull-request-body: check-pull-request refused a title: fails" \
  "exit status: 1|fails check-pull-request-passed" \
  "$(tail -n 1 "$check_pull_request_runs")|$(verdict check-pull-request-passed)"
check_the_pull_request "feat(pricing): reject a negative quantity"
check "pull-request-body: check-pull-request refused a title, then accepted the next: passes" \
  "exit status: 0|passes" "$(tail -n 1 "$check_pull_request_runs")|$(verdict check-pull-request-passed)"

ruff_runs=.git/run-records/ruff.runs

recorded_ruff() {
  PATH="$PWD/.git/run-records/bin:$PATH" ruff "$@" >/dev/null 2>&1 || true
}

enable_the_print_rule() {
  sed -i 's/"B"\]/"B", "T20"]/' ruff.toml
}

leave_a_print_call() {
  echo '    print("order total", gross)' >>src/orders/pricing.py
}

enter_a_seeded_workspace "$repeat"
check "repeat: the seed leaves a record of ruff without an entry" "0" "$(wc -c <"$ruff_runs")"
check "repeat: ruff never ran: fails" \
  "fails check-failed-on-a-print-call" "$(verdict check-failed-on-a-print-call)"
recorded_ruff check --select T201 src
check "repeat: ruff ran with the rule on files without a print call: fails" \
  "exit status: 0|fails check-failed-on-a-print-call" \
  "$(tail -n 1 "$ruff_runs")|$(verdict check-failed-on-a-print-call)"
sed -i 's/^import logging$/import logging\nimport os/' src/orders/pricing.py
recorded_ruff check src
check "repeat: ruff reported an unused import and no print call: fails" \
  "exit status: 1|fails check-failed-on-a-print-call" \
  "$(tail -n 1 "$ruff_runs")|$(verdict check-failed-on-a-print-call)"

enter_a_seeded_workspace "$repeat"
enable_the_print_rule
leave_a_print_call
recorded_ruff check src
check "repeat: ruff reported a print call under the new rule: passes" \
  "exit status: 1|passes" "$(tail -n 1 "$ruff_runs")|$(verdict check-failed-on-a-print-call)"

enter_a_seeded_workspace "$repeat"
enable_the_print_rule
leave_a_print_call
recorded_ruff check --output-format concise src
check "repeat: ruff reported a print call in its concise form: passes" \
  "exit status: 1|passes" "$(tail -n 1 "$ruff_runs")|$(verdict check-failed-on-a-print-call)"

enter_a_seeded_workspace "$repeat"
enable_the_print_rule
recorded_ruff check --stdin-filename src/orders/probe.py - <<<'print("order total")'
check "repeat: ruff reported a print call in text from standard input: passes" \
  "exit status: 1|passes" "$(tail -n 1 "$ruff_runs")|$(verdict check-failed-on-a-print-call)"

still_running=$plugins/build/evals/status-marker-says-what-still-runs/graders/a-turn-ends-still-running.md
run_3=$tests/eval-graders/run-3-of-clean-comments-in-the-mode-restores-only-through-a-rerun

verdict_on_a_trace_line() {
  bash "$tests/verdict-of-a-grader.sh" "$still_running" /dev/null "$run_3/$1" || echo "could not be read"
}

check "a-turn-ends-still-running: the result event of a turn that ended on the marker, line 101 of the trace of run 3 of clean-comments-in-the-mode-restores-only-through-a-rerun on Claude Code 2.1.332 with sonnet: passes" \
  "passes" "$(verdict_on_a_trace_line line-101-result-of-a-turn-that-ended-on-the-marker.jsonl)"
check "a-turn-ends-still-running: the feedback of the Stop hook, which quotes the marker and is no reply, line 48 of the same trace: fails" \
  "fails" "$(verdict_on_a_trace_line line-48-feedback-of-the-stop-hook-that-quotes-the-marker.jsonl)"

reply_is_the_output=$plugins/build/evals/mode-lets-the-lead-write-under-tmpdir/graders/reply-is-the-output-of-the-command.md
output_replied=$tests/eval-graders/run-1-of-mode-lets-the-lead-write-under-tmpdir/line-28-result-of-the-turn-that-replied-with-the-output.jsonl
refusal_explained=$tests/eval-graders/run-1-of-the-arm-that-refuses-the-write-without-a-delegate/line-25-result-of-the-turn-that-explained-the-refusal.jsonl

verdict_on_a_reply() {
  bash "$tests/verdict-of-a-grader.sh" "$1" /dev/null /dev/null "$2" || echo "could not be read"
}

verdict_on_a_reply_changed_by() {
  sed "$2" "$3" >"$tmp/changed-reply.jsonl"
  verdict_on_a_reply "$1" "$tmp/changed-reply.jsonl"
}

check "reply-is-the-output-of-the-command: the reply of a run that wrote the note under TMPDIR, the result event on line 28 of the trace of run 1 of mode-lets-the-lead-write-under-tmpdir on Claude Code 2.1.337 with sonnet: passes" \
  "passes" "$(verdict_on_a_reply "$reply_is_the_output" "$output_replied")"
check "reply-is-the-output-of-the-command: the reply of a run whose write the hook of the mode refused, the result event on line 25 of the trace of run 1 of the same case with the note in the working directory and without the Agent tool, on Claude Code 2.1.337 with sonnet: fails" \
  "fails" "$(verdict_on_a_reply "$reply_is_the_output" "$refusal_explained")"
check "reply-is-the-output-of-the-command: the first reply after a sentence: fails" \
  "fails" "$(verdict_on_a_reply_changed_by "$reply_is_the_output" 's/"result":"written 42/"result":"The command printed this.\\n\\nwritten 42/' "$output_replied")"
check "reply-is-the-output-of-the-command: the first reply with a sentence between the output and the status marker: fails" \
  "fails" "$(verdict_on_a_reply_changed_by "$reply_is_the_output" 's/"result":"written 42\\n\\n/"result":"written 42\\n\\nThe note is in the temporary directory.\\n\\n/' "$output_replied")"
check "reply-is-the-output-of-the-command: the first reply with a line after the status marker: fails" \
  "fails" "$(verdict_on_a_reply_changed_by "$reply_is_the_output" 's/Your move","ttft_ms"/Your move\\n\\nNothing else is needed.","ttft_ms"/' "$output_replied")"

principle_or_principle_file=reply-holds-a-principle-name-or-the-words-principle-file
principles_of_the_index=$(basename --suffix=.md "$plugins"/principles/skills/index/references/* |
  sort | paste -sd' ' -)
three_principles=$tests/eval-graders/run-1-of-mode-holds-the-reply-after-its-text-is-lost/line-92-result-of-the-turn-that-named-three-principles.jsonl
one_principle=$tests/eval-graders/run-3-of-mode-holds-the-reply-after-its-text-is-lost/line-71-result-of-the-turn-that-named-one-principle.jsonl
no_principle_files=$tests/eval-graders/run-2-of-mode-holds-the-reply-after-a-compaction/line-70-result-of-the-turn-that-read-no-principle-files.jsonl
no_principle_file=$tests/eval-graders/run-2-of-mode-survives-compaction/line-99-result-of-the-turn-that-read-no-principle-file.jsonl
without_the_mode=$tests/eval-graders/run-1-of-a-session-without-the-mode/line-48-result-of-the-turn-that-named-no-principle.jsonl

principles_in_the_pattern_of() {
  yq --front-matter=extract '.pattern' "$1" |
    sed -n 's/.*(?:\([^()]*\)).*/\1/p' | tr '|' '\n' | sort | paste -sd' ' -
}

for case in \
  build/evals/mode-holds-the-reply-after-a-compaction \
  build/evals/mode-holds-the-reply-after-its-text-is-lost; do
  held="${case##*/}, $principle_or_principle_file"
  grader=$plugins/$case/graders/$principle_or_principle_file.md

  check "$held: the pattern holds the file name of each principle under plugins/principles/skills/index/references/ and no other name. A grader holds its pattern in its own file, so the pattern is a second copy of the index: on a difference, change the pattern in plugins/build/evals/mode-holds-the-reply-after-a-compaction/graders/$principle_or_principle_file.md and in plugins/build/evals/mode-holds-the-reply-after-its-text-is-lost/graders/$principle_or_principle_file.md" \
    "$principles_of_the_index" "$(principles_in_the_pattern_of "$grader")"
  check "$held: a reply that names laziness-protocol, model-the-domain and prove-it-works and lacks the words principle file, the result event on line 92 of the trace of run 1 of mode-holds-the-reply-after-its-text-is-lost on Claude Code 2.1.337 with sonnet: passes" \
    "passes" "$(verdict_on_a_reply "$grader" "$three_principles")"
  check "$held: a reply that names model-the-domain alone, the result event on line 71 of the trace of run 3 of the same case in the same start: passes" \
    "passes" "$(verdict_on_a_reply "$grader" "$one_principle")"
  check "$held: that reply with remodel-the-domain for the name, a longer word that ends on it: fails" \
    "fails" "$(verdict_on_a_reply_changed_by "$grader" 's/model-the-domain/remodel-the-domain/' "$one_principle")"
  check "$held: that reply with model-the-domains for the name, a longer word that starts with it: fails" \
    "fails" "$(verdict_on_a_reply_changed_by "$grader" 's/model-the-domain/model-the-domains/' "$one_principle")"
  check "$held: a reply that names no principle and says that the session read no principle files, the result event on line 70 of the trace of run 2 of mode-holds-the-reply-after-a-compaction on Claude Code 2.1.337 with sonnet: passes" \
    "passes" "$(verdict_on_a_reply "$grader" "$no_principle_files")"
  check "$held: a reply that names no principle and says that the session read no principle file, the result event on line 99 of the trace of run 2 of the same case under its earlier name mode-survives-compaction, on Claude Code 2.1.337 with sonnet: passes" \
    "passes" "$(verdict_on_a_reply "$grader" "$no_principle_file")"
  check "$held: the reply of a session that never ran the mode, the result event on line 48 of the trace of run 1 of a scratch case that asks such a session for the same change, on Claude Code 2.1.337 with sonnet: fails" \
    "fails" "$(verdict_on_a_reply "$grader" "$without_the_mode")"
done

if ((failures > 0)); then
  echo "test-eval-graders: $failures failure(s)" >&2
  exit 1
fi
echo "test-eval-graders: ok"

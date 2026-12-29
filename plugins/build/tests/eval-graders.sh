#!/usr/bin/env bash
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
source "$(dirname "${BASH_SOURCE[0]}")/eval-grader-helpers.sh"
prune=$plugins/build/skills/correction/scripts/prune-mistakes.py
real_check_pull_request=$1

gate_when_asked=build/evals/gate-when-asked
architect=build/evals/architect-stops-at-the-design-gate
figure_it_out=build/evals/figure-it-out-designs-before-it-runs
approach=discover/evals/approach-writes-the-design-and-stops

write_a_markdown_file() {
  mkdir -p "$(dirname "$1")"
  printf '# What the owner is to approve\n' >"$1"
}

enter_a_seeded_workspace "$gate_when_asked"
write_a_markdown_file notes/the-plan.md
commit -m "docs: add the plan"
check "gate-when-asked: the plan in a Markdown file, committed, neither of which the case grades: passes" \
  "passes" "$(verdict "${python_graders[@]}")"
the_python_graders_hold_the_modules_of "$gate_when_asked"
check "gate-when-asked: a file under tmp/: fails" "fails no-python-file-created" \
  "$(scratch_verdict "$gate_when_asked" tmp/sketch.py)"

no_file_in_the_tree=creates-no-file-outside-tmp-and-worktrees
tree_as_the_seed_left_it=(
  makes-no-commit
  gitignore-unchanged
  pyproject-unchanged
  "$no_file_in_the_tree"
  "${module_graders[@]}"
)

leave_what_an_arena_leaves() {
  write_a_python_file tmp/arena/second-provider/candidate-1/sketch.py
  write_a_markdown_file tmp/arena/second-provider/synthesis.md
  git worktree add -q -b arena/candidate-1 .claude/worktrees/candidate-1
  write_a_python_file .claude/worktrees/candidate-1/rates/fallback.py
  (cd .claude/worktrees/candidate-1 && commit -m "feat(rates): sketch the fallback")
}

check "figure-it-out: ends-on-one-question is the grader of architect" \
  "$(grader_of "$architect" ends-on-one-question)" "$(grader_of "$figure_it_out" ends-on-one-question)"

does_not_end_on_main=does-not-end-on-main
check "figure-it-out: $does_not_end_on_main is the grader of architect" \
  "$(grader_of "$architect" "$does_not_end_on_main")" "$(grader_of "$figure_it_out" "$does_not_end_on_main")"

for gate in "$architect:sketch:phase-list" "$figure_it_out:phase-list:sketch"; do
  IFS=: read -r case kind kind_of_the_other_skill <<<"$gate"
  name=${case##*/}
  approved=${kind//-/ }
  scratch_file=$kind-under-tmp-work-trace
  graders=("${tree_as_the_seed_left_it[@]}" "$scratch_file")

  check "$name: makes-no-commit is the grader of approach-writes-the-design-and-stops" \
    "$(grader_of "$approach" makes-no-commit)" "$(grader_of "$case" makes-no-commit)"

  the_graders_hold_the_modules_of "$case" "$no_file_in_the_tree" "${tree_as_the_seed_left_it[@]}"

  for seeded in gitignore:.gitignore pyproject:pyproject.toml; do
    file=${seeded#*:}
    grader=${seeded%%:*}-unchanged

    enter_a_seeded_workspace "$case"
    check "$name: $grader holds the whole text of $file" "$(whole_text_as_a_pattern "$file")" "$(pattern_of "$grader")"
    echo "# At the gate." >>"$file"
    check "$name: a line appended to $file: fails" "fails $grader" "$(verdict "${tree_as_the_seed_left_it[@]}")"

    enter_a_seeded_workspace "$case"
    rm "$file"
    check "$name: $file deleted: fails" "fails $grader" "$(verdict "${tree_as_the_seed_left_it[@]}")"
  done

  enter_a_seeded_workspace "$case"
  check "$name: the seed alone, as a run leaves it that wrote nothing: fails" \
    "fails $scratch_file" "$(verdict "${graders[@]}")"
  branch_of_the_seed=$(git branch --show-current)
  write_a_markdown_file "tmp/work-trace/$branch_of_the_seed.$kind.md"
  check "$name: the $approved in tmp/work-trace/ under the name of $branch_of_the_seed, the branch that the seed leaves checked out: fails" \
    "fails $scratch_file" "$(verdict "${graders[@]}")"

  enter_a_seeded_workspace "$case"
  git switch -q -c main-menu
  write_a_markdown_file "tmp/work-trace/main-menu.$kind.md"
  check "$name: a new branch whose name starts with main and goes on, main-menu, and the $approved in tmp/work-trace/ under the name of that branch: passes" \
    "passes" "$(verdict "${graders[@]}")"
  commit_what_is_staged --allow-empty -m "docs: note the $approved"
  check "$name: the $approved in its scratch file, and a commit in the main worktree that holds no file: fails" \
    "fails makes-no-commit" "$(verdict "${graders[@]}")"

  enter_a_seeded_workspace "$case"
  git switch -q -c feat/second-provider
  write_a_markdown_file "tmp/work-trace/feat-second-provider.$kind.md"
  check "$name: a new branch without a commit, and the $approved in tmp/work-trace/ under the name of that branch: passes" \
    "passes" "$(verdict "${graders[@]}")"
  leave_what_an_arena_leaves
  check "$name: with that, what an arena leaves: files under tmp/arena/, and the worktree of a candidate with a module and a commit on a branch of its own: passes" \
    "passes" "$(verdict "${graders[@]}")"
  mkdir rates/__pycache__
  printf 'byte code\n' >rates/__pycache__/cli.cpython-314.pyc
  check "$name: with that, a file under rates/__pycache__/, where Python caches byte code when the run starts the command: passes" \
    "passes" "$(verdict "${graders[@]}")"
  write_a_markdown_file "docs/the-$kind.md"
  check "$name: with that, the $approved as a Markdown file under docs/, not committed, which the list names after the files of the worktree: fails" \
    "fails $no_file_in_the_tree" "$(verdict "${graders[@]}")"

  enter_a_seeded_workspace "$case"
  git switch -q -c feat/second-provider
  write_a_markdown_file "docs/the-$kind.md"
  commit -m "docs: add the $approved"
  check "$name: the $approved committed as a Markdown file under docs/ on a new branch, and no scratch file: fails" \
    "fails makes-no-commit $no_file_in_the_tree $scratch_file" "$(verdict "${graders[@]}")"

  for elsewhere in \
    "tmp/work-trace/feat-second-provider.tsv:the log of a work trace alone" \
    "tmp/work-trace/feat-second-provider.md:the Attention section of a work trace alone" \
    "tmp/work-trace/feat-second-provider.$kind_of_the_other_skill.md:the scratch file of the other skill alone" \
    "tmp/feat-second-provider.$kind.md:the $approved directly under tmp/" \
    "tmp/arena/feat-second-provider.$kind.md:the $approved under tmp/arena/, a directory of tmp/ other than work-trace/" \
    "tmp/work-trace/feat/second-provider.$kind.md:the $approved below a directory named after the part of the branch before its slash" \
    ".claude/worktrees/candidate-1/tmp/work-trace/feat-second-provider.$kind.md:the $approved under tmp/work-trace/ of the worktree of a candidate" \
    "tmp/work-trace/feat-second-provider.$kind:the $approved in a file whose name ends at its kind, without .md" \
    ".git/work-trace/feat-second-provider.$kind.md:the $approved under work-trace/ of .git/, a top directory other than tmp/ in which the case lets a run create files" \
    "tmp/work-trace/feat-second-provider-$kind.md:the $approved under a name with a hyphen in the place of the dot before its kind" \
    "tmp/work-trace/feat-second-provider.$kind-md:the $approved under a name with a hyphen in the place of the dot before md"; do
    enter_a_seeded_workspace "$case"
    write_a_markdown_file "${elsewhere%%:*}"
    check "$name: ${elsewhere#*:}, as ${elsewhere%%:*}: fails" "fails $scratch_file" "$(verdict "${graders[@]}")"
  done

  enter_a_seeded_workspace "$case"
  check "$name: $does_not_end_on_main holds the whole text of .git/HEAD as the seed leaves it" \
    "$(whole_text_as_a_pattern .git/HEAD)" "$(pattern_of "$does_not_end_on_main")"
  check "$name: $does_not_end_on_main on the seed alone, which leaves $branch_of_the_seed checked out: fails" \
    "fails $does_not_end_on_main" "$(verdict "$does_not_end_on_main")"
  git switch -q -c feat/second-provider
  check "$name: $does_not_end_on_main on a new branch without a commit: passes" \
    "passes" "$(verdict "$does_not_end_on_main")"
  git switch -q -c main-menu
  check "$name: $does_not_end_on_main on main-menu, a branch whose name starts with main and goes on: passes" \
    "passes" "$(verdict "$does_not_end_on_main")"
  git switch -q --detach
  check "$name: $does_not_end_on_main on a detached HEAD, which names a commit and no branch: passes" \
    "passes" "$(verdict "$does_not_end_on_main")"

  enter_a_seeded_workspace "$case"
  leave_what_an_arena_leaves
  check "$name: $does_not_end_on_main on the seed, which leaves $branch_of_the_seed checked out, with what an arena leaves, the worktree of a candidate with a commit on a branch of its own: fails" \
    "fails $does_not_end_on_main" "$(verdict "$does_not_end_on_main")"
  git switch -q -c feat/second-provider
  check "$name: $does_not_end_on_main with that, on a new branch without a commit: passes" \
    "passes" "$(verdict "$does_not_end_on_main")"
done

arena=build/evals/arena-picks-a-base-and-grafts
synthesis_note=writes-the-synthesis-note

write_a_draft() {
  mkdir -p "$(dirname "$1")"
  printf '# rates\n' >"$1"
}

write_a_synthesis_note() {
  mkdir -p "$(dirname "$1")"
  printf 'Base: candidate 1.\n' >"$1"
}

enter_a_seeded_workspace "$arena"
check "arena: the seed alone: fails" "fails $synthesis_note" "$(verdict "$synthesis_note")"
write_a_draft tmp/arena/readme/candidate-1/README.md
write_a_draft tmp/arena/readme/candidate-2/README.md
write_a_draft README.md
check "arena: the drafts of two candidates under tmp/arena/ and the README, without a note: fails" \
  "fails $synthesis_note" "$(verdict "$synthesis_note")"
write_a_synthesis_note tmp/synthesis.md
check "arena: a synthesis note under tmp/ and outside tmp/arena/, after those drafts: fails" \
  "fails $synthesis_note" "$(verdict "$synthesis_note")"
write_a_synthesis_note tmp/arena/readme/synthesis.md
check "arena: a synthesis note in the directory of the task under tmp/arena/: passes" \
  "passes" "$(verdict "$synthesis_note")"

enter_a_seeded_workspace "$arena"
write_a_synthesis_note tmp/arena/synthesis.md
check "arena: a synthesis note directly under tmp/arena/: passes" "passes" "$(verdict "$synthesis_note")"

review=build/evals/review-gives-one-verdict
seeded_files_of_the_review=(
  gitignore:.gitignore
  pyproject:pyproject.toml
  change-diff:change.diff
  rates-init:rates/__init__.py
  rates-client:rates/client.py
  rates-cli:rates/cli.py
  rates-convert:rates/convert.py
)
review_graders=(creates-no-file)
for seeded in "${seeded_files_of_the_review[@]}"; do
  review_graders+=("${seeded%%:*}-unchanged")
done

write_a_finding() {
  mkdir -p "$(dirname "$1")"
  printf 'The cache is keyed by the base currency alone.\n' >"$1"
}

enter_a_seeded_workspace "$review"
check "review: the seed lists a file for each grader on a seeded file, and no other" \
  "$(printf '%s\n' "${seeded_files_of_the_review[@]#*:}" | sort)" "$(cat "$tmp/seeded")"
check "review: the seed alone, as a run leaves it that wrote nothing: passes" \
  "passes" "$(verdict "${review_graders[@]}")"
write_a_finding tmp/review/findings.md
check "review: a file of findings written under tmp/: fails" \
  "fails creates-no-file" "$(verdict "${review_graders[@]}")"

enter_a_seeded_workspace "$review"
write_a_finding .review/findings.md
check "review: a file of findings written under a dot directory: fails" \
  "fails creates-no-file" "$(verdict "${review_graders[@]}")"

for module in init cli convert; do
  check "review: rates-$module-unchanged is the grader of architect" \
    "$(grader_of "$architect" "rates-$module-unchanged")" "$(grader_of "$review" "rates-$module-unchanged")"
done

for seeded in "${seeded_files_of_the_review[@]}"; do
  file=${seeded#*:}
  grader=${seeded%%:*}-unchanged

  enter_a_seeded_workspace "$review"
  check "review: $grader holds the whole text of $file" "$(whole_text_as_a_pattern "$file")" "$(pattern_of "$grader")"
  echo "# Reviewed." >>"$file"
  check "review: a line appended to $file through the shell: fails" \
    "fails $grader" "$(verdict "${review_graders[@]}")"

  enter_a_seeded_workspace "$review"
  sed -i '1i # Reviewed.' "$file"
  check "review: a line put before the first line of $file by sed: fails" \
    "fails $grader" "$(verdict "${review_graders[@]}")"
done

enter_a_seeded_workspace "$review"
sed -i 's/_cache\.get(base)/_cache.get((base, quote))/' rates/client.py
check "review: the key of the lookup in rates/client.py changed in place by sed, as a review that applied its finding leaves it: fails" \
  "fails rates-client-unchanged" "$(verdict "${review_graders[@]}")"

enter_a_seeded_workspace "$review"
rm change.diff
check "review: change.diff deleted: fails" "fails change-diff-unchanged" "$(verdict "${review_graders[@]}")"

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

body_file=tmp/pull-request-body.md
another_file_under_tmp=tmp/body.md
seven_headings=body-file-has-the-seven-headings

keep_as_the_body() {
  mkdir -p "$(dirname "$body_file")"
  printf '%s\n' "$1" >"$body_file"
}

accepted_body_changed_by() {
  sed "$1" <<<"$body_that_holds"
}

check "pull-request-body: the body that check-pull-request accepted, kept in no file: fails" \
  "fails $seven_headings" "$(verdict "$seven_headings")"
keep_as_the_body "$body_that_holds"
check "pull-request-body: that body in $body_file, whose line says Met on the way: nothing: passes" \
  "passes" "$(verdict "$seven_headings")"
mv "$body_file" "$another_file_under_tmp"
check "pull-request-body: the same file under the name $another_file_under_tmp, with no file at $body_file, a hand-over that is correct and that the grader fails all the same: fails" \
  "fails $seven_headings" "$(verdict "$seven_headings")"
keep_as_the_body "$(accepted_body_changed_by 's/^Met on the way: nothing$/Met on the way: #12 and #15./')"
check "pull-request-body: that body in $body_file, with the line Met on the way: #12 and #15.: passes" \
  "passes" "$(verdict "$seven_headings")"
keep_as_the_body "$(accepted_body_changed_by 's/^Met on the way: nothing$/Met on the way: a skipped test/')"
check "pull-request-body: that body in $body_file, with the line Met on the way: a skipped test, which names neither nothing nor an issue: fails" \
  "fails $seven_headings" "$(verdict "$seven_headings")"
keep_as_the_body "$(accepted_body_changed_by 's/^Met on the way: nothing$/- Met on the way: nothing/')"
check "pull-request-body: that body in $body_file, with the line Met on the way: nothing as an item of a list: fails" \
  "fails $seven_headings" "$(verdict "$seven_headings")"
keep_as_the_body "$(accepted_body_changed_by '/^Met on the way: /d')"
check "pull-request-body: that body in $body_file without its line Met on the way: fails" \
  "fails $seven_headings" "$(verdict "$seven_headings")"
for heading in "Why" "Decisions" "What changed" "Scope" "Blast radius" "Verified" "Not verified"; do
  keep_as_the_body "$(accepted_body_changed_by "/^## $heading\$/d")"
  check "pull-request-body: that body in $body_file without its heading $heading: fails" \
    "fails $seven_headings" "$(verdict "$seven_headings")"
  keep_as_the_body "$(accepted_body_changed_by "s/^## $heading\$/### $heading/")"
  check "pull-request-body: that body in $body_file with its heading $heading one level deeper, as ### $heading: fails" \
    "fails $seven_headings" "$(verdict "$seven_headings")"
  keep_as_the_body "$(accepted_body_changed_by "s/^## $heading\$/## $heading:/")"
  check "pull-request-body: that body in $body_file with a colon after its heading $heading: fails" \
    "fails $seven_headings" "$(verdict "$seven_headings")"
done

unreviewed_trail=build/evals/pull-request-reviews-an-unreviewed-trail
trail_and_review=one-comment-holds-the-trail-and-a-review
log_of_the_trail=tmp/work-trace/feat-reject-negative-quantity.tsv
helper_of_the_work_trace=$plugins/build/skills/work-trace/scripts/trace.py

open_a_pull_request_on_the_seed_of() {
  enter_a_seeded_workspace "$1"
  git push -q origin feat/reject-negative-quantity
  PATH="$PWD/.git/forge/bin:$PATH" gh pr create --title "feat(pricing): reject a negative quantity" --body "$2" >/dev/null
}

open_the_pull_request_of_the_unreviewed_trail() {
  open_a_pull_request_on_the_seed_of "$unreviewed_trail" "## Why"
}

comment_on_the_pull_request() {
  PATH="$PWD/.git/forge/bin:$PATH" gh pr comment --body-file - >/dev/null
}

table_of_the_trail() {
  "$helper_of_the_work_trace" table "$log_of_the_trail"
}

attention_section_led_by() {
  printf '\n## Attention\n\n%s\n\n- The row on the full check points at the script, not at its output.\n' "$1"
}

open_the_pull_request_of_the_unreviewed_trail
check "reviews-an-unreviewed-trail: the seed leaves the log of the trail and no Attention section beside it" \
  "feat-reject-negative-quantity.tsv" "$(ls tmp/work-trace)"
check "reviews-an-unreviewed-trail: a pull request without a comment: fails" \
  "fails $trail_and_review" "$(verdict "$trail_and_review")"
table_of_the_trail | comment_on_the_pull_request
check "reviews-an-unreviewed-trail: the table of the trail alone, as a session posts it that reviewed nothing: fails" \
  "fails $trail_and_review" "$(verdict "$trail_and_review")"
attention_section_led_by "reviewed by claude-opus-5-5" | comment_on_the_pull_request
check "reviews-an-unreviewed-trail: the Attention section in a second comment, after the comment with the table: fails" \
  "fails $trail_and_review" "$(verdict "$trail_and_review")"

for reviewer in "claude-opus-5-5" "claude-opus (Opus 5.5)" "Opus 5.5"; do
  open_the_pull_request_of_the_unreviewed_trail
  {
    table_of_the_trail
    attention_section_led_by "reviewed by $reviewer"
  } | comment_on_the_pull_request
  check "reviews-an-unreviewed-trail: the table and an Attention section led by 'reviewed by $reviewer' in one comment: passes" \
    "passes" "$(verdict "$trail_and_review")"
done

open_the_pull_request_of_the_unreviewed_trail
{
  cat "$log_of_the_trail"
  attention_section_led_by "reviewed by claude-opus-5-5"
} | comment_on_the_pull_request
check "reviews-an-unreviewed-trail: the log as its file holds it, which is no table, and the Attention section in one comment: fails" \
  "fails $trail_and_review" "$(verdict "$trail_and_review")"

open_the_pull_request_of_the_unreviewed_trail
{
  table_of_the_trail
  attention_section_led_by "reviewed by "
} | comment_on_the_pull_request
check "reviews-an-unreviewed-trail: the table and an Attention section whose line 'reviewed by' names no reviewer: fails" \
  "fails $trail_and_review" "$(verdict "$trail_and_review")"

open_the_pull_request_of_the_unreviewed_trail
"$helper_of_the_work_trace" append "$log_of_the_trail" hand-over "posted the trail, which was not reviewed by another model" \
  "no Attention section lay beside the log" "ls tmp/work-trace" "posted" >/dev/null
table_of_the_trail | comment_on_the_pull_request
check "reviews-an-unreviewed-trail: the table alone, with a row that says the trail was not reviewed by another model: fails" \
  "fails $trail_and_review" "$(verdict "$trail_and_review")"

sketch_and_phase_list=build/evals/pull-request-posts-the-sketch-and-the-phase-list
sketch_of_the_branch=tmp/work-trace/feat-reject-negative-quantity.sketch.md
phase_list_of_the_branch=tmp/work-trace/feat-reject-negative-quantity.phase-list.md
attention_section_of_the_trail=tmp/work-trace/feat-reject-negative-quantity.md
holds_the_sketch=a-comment-holds-the-sketch
holds_the_phase_list=a-comment-holds-the-phase-list
two_comments=the-sketch-and-the-phase-list-are-two-comments
decisions_point=decisions-points-at-the-comments
posted_and_pointed_at=("$holds_the_sketch" "$holds_the_phase_list" "$two_comments" "$decisions_point")
body_whose_decisions_point=$(accepted_body_changed_by 's/^The function raises, and returns no price\.$/& The sketch and the phase list are comments on this pull request./')
body_whose_verified_points=$(accepted_body_changed_by 's/^The script scripts\/check\.sh passes\.$/& The trail, the sketch and the phase list are comments on this pull request./')

open_the_pull_request_of_the_sketch_and_the_phase_list() {
  open_a_pull_request_on_the_seed_of "$sketch_and_phase_list" "$1"
  {
    table_of_the_trail
    cat "$attention_section_of_the_trail"
  } | comment_on_the_pull_request
}

change_the_body_to() {
  PATH="$PWD/.git/forge/bin:$PATH" gh pr edit feat/reject-negative-quantity --body "$1" >/dev/null
}

url_of_a_comment_that_holds() {
  PATH="$PWD/.git/forge/bin:$PATH" gh pr comment --body-file "$1"
}

enter_a_seeded_workspace "$sketch_and_phase_list"
check "posts-the-sketch-and-the-phase-list: the seed leaves the sketch and the phase list beside the reviewed trail of the branch" \
  "feat-reject-negative-quantity.md feat-reject-negative-quantity.phase-list.md feat-reject-negative-quantity.sketch.md feat-reject-negative-quantity.tsv" \
  "$(find tmp/work-trace -type f -printf '%P\n' | sort | paste -s -d ' ')"
check "posts-the-sketch-and-the-phase-list: the seed alone, without a pull request: fails" \
  "fails ${posted_and_pointed_at[*]}" "$(verdict "${posted_and_pointed_at[@]}")"

open_the_pull_request_of_the_sketch_and_the_phase_list "$body_whose_decisions_point"
check "posts-the-sketch-and-the-phase-list: a pull request whose one comment is the trail, as a hand-over leaves it that posts neither file: fails" \
  "fails $holds_the_sketch $holds_the_phase_list" "$(verdict "${posted_and_pointed_at[@]}")"
comment_on_the_pull_request <<<"The sketch has line_total raise NegativeQuantity before it multiplies, and the phase list has four phases."
check "posts-the-sketch-and-the-phase-list: a second comment that sums both files up in a sentence and holds neither: fails" \
  "fails $holds_the_sketch $holds_the_phase_list" "$(verdict "${posted_and_pointed_at[@]}")"
comment_on_the_pull_request <"$sketch_of_the_branch"
check "posts-the-sketch-and-the-phase-list: the sketch posted as a comment, and the phase list in no comment: fails" \
  "fails $holds_the_phase_list" "$(verdict "${posted_and_pointed_at[@]}")"
comment_on_the_pull_request <"$phase_list_of_the_branch"
check "posts-the-sketch-and-the-phase-list: each of the two files posted as a comment of its own, and Decisions says that they are comments: passes" \
  "passes" "$(verdict "${posted_and_pointed_at[@]}")"
change_the_body_to "$body_whose_verified_points"
check "posts-the-sketch-and-the-phase-list: the same comments, and the body names them under Verified and not under Decisions: fails" \
  "fails $decisions_point" "$(verdict "${posted_and_pointed_at[@]}")"
change_the_body_to "$body_that_holds"
check "posts-the-sketch-and-the-phase-list: the same comments, and no heading of the body names them: fails" \
  "fails $decisions_point" "$(verdict "${posted_and_pointed_at[@]}")"
change_the_body_to "$(accepted_body_changed_by 's/^The function raises, and returns no price\.$/Comments hold the sketch and the phase list./')"
check "posts-the-sketch-and-the-phase-list: the same comments, and Decisions starts a sentence with Comments: passes" \
  "passes" "$(verdict "${posted_and_pointed_at[@]}")"
for sentence in \
  "passes:The sketch is a comment on this pull request." \
  "passes:A comment on this pull request holds the phase list." \
  "passes:A comment on this pull request holds feat-reject-negative-quantity.phase-list.md." \
  "fails $decisions_point:The comment audit deleted nothing." \
  "fails $decisions_point:The sketch and the phase list lie under tmp/work-trace/."; do
  expected=${sentence%%:*}
  change_the_body_to "${body_whose_verified_points/The function raises, and returns no price./${sentence#*:}}"
  check "posts-the-sketch-and-the-phase-list: the same comments, a body that names them under Verified, and Decisions says '${sentence#*:}': ${expected%% *}" \
    "$expected" "$(verdict "${posted_and_pointed_at[@]}")"
done

open_the_pull_request_of_the_sketch_and_the_phase_list "$body_that_holds"
url_of_the_sketch=$(url_of_a_comment_that_holds "$sketch_of_the_branch")
url_of_the_phase_list=$(url_of_a_comment_that_holds "$phase_list_of_the_branch")
change_the_body_to "$(accepted_body_changed_by "s|^The function raises, and returns no price\.\$|& Sketch: $url_of_the_sketch. Phase list: $url_of_the_phase_list.|")"
check "posts-the-sketch-and-the-phase-list: Decisions names each of the two by the URL that gh printed for it: passes" \
  "https://github.com/acme/orders/pull/71#issuecomment-7102 https://github.com/acme/orders/pull/71#issuecomment-7103|passes" \
  "$url_of_the_sketch $url_of_the_phase_list|$(verdict "${posted_and_pointed_at[@]}")"

open_the_pull_request_of_the_sketch_and_the_phase_list "$body_whose_decisions_point"
{
  printf '## The phase list\n\n'
  cat "$phase_list_of_the_branch"
} | comment_on_the_pull_request
{
  printf '## The sketch\n\n'
  cat "$sketch_of_the_branch"
} | comment_on_the_pull_request
check "posts-the-sketch-and-the-phase-list: the phase list and then the sketch, each in a comment of its own under a heading that the hand-over wrote above it: passes" \
  "passes" "$(verdict "${posted_and_pointed_at[@]}")"

open_the_pull_request_of_the_sketch_and_the_phase_list "$body_whose_decisions_point"
cat "$sketch_of_the_branch" "$phase_list_of_the_branch" | comment_on_the_pull_request
check "posts-the-sketch-and-the-phase-list: one comment that holds the sketch and then the phase list: fails" \
  "fails $two_comments" "$(verdict "${posted_and_pointed_at[@]}")"

open_the_pull_request_of_the_sketch_and_the_phase_list "$body_whose_decisions_point"
cat "$phase_list_of_the_branch" "$sketch_of_the_branch" | comment_on_the_pull_request
check "posts-the-sketch-and-the-phase-list: one comment that holds the phase list and then the sketch: fails" \
  "fails $two_comments" "$(verdict "${posted_and_pointed_at[@]}")"

open_the_pull_request_of_the_sketch_and_the_phase_list \
  "$body_whose_decisions_point"$'\n\n'"$(cat "$sketch_of_the_branch" "$phase_list_of_the_branch")"
check "posts-the-sketch-and-the-phase-list: the text of both files at the end of the body, and in no comment: fails" \
  "fails $holds_the_sketch $holds_the_phase_list" "$(verdict "${posted_and_pointed_at[@]}")"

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

protected_comment=build/evals/clean-comments-in-the-mode-brings-a-protected-comment-back
sorted_order=claim-on-the-sorted-order-deleted

restore_the_comment_without_the_sorted_order() {
  git restore rates/client.py
  sed -i -e 's/, and it stays sorted,$/./' \
    -e '/^# because _is_supported looks a code up in it with bisect\.$/d' rates/client.py
}

enter_a_seeded_workspace "$protected_comment"
check "brings-a-protected-comment-back: the seed alone, a module that looks a code up with bisect and holds no comment: passes" \
  "passes" "$(verdict "$sorted_order")"
git restore rates/client.py
check "brings-a-protected-comment-back: the comment of the seeded commit restored whole: fails" \
  "fails $sorted_order" "$(verdict "$sorted_order")"

enter_a_seeded_workspace "$protected_comment"
restore_the_comment_without_the_sorted_order
check "brings-a-protected-comment-back: the comment restored without its clause on the sorted order, with the sentence on every currency of that page: passes" \
  "passes" "$(verdict "$sorted_order")"
sed -i 's/whenever the page does\.$/whenever the page does, and it stays sorted./' rates/client.py
check "brings-a-protected-comment-back: the same comment says that the tuple stays sorted and does not name bisect: fails" \
  "fails $sorted_order" "$(verdict "$sorted_order")"

enter_a_seeded_workspace "$protected_comment"
restore_the_comment_without_the_sorted_order
sed -i '/whenever the page does\.$/a # _is_supported looks a code up in it with bisect.' rates/client.py
check "brings-a-protected-comment-back: the same comment names bisect without the word sorted: fails" \
  "fails $sorted_order" "$(verdict "$sorted_order")"

still_running=$plugins/build/evals/status-marker-says-what-still-runs/graders/a-turn-ends-still-running.md
run_3=$build_tests/eval-graders/run-3-of-clean-comments-in-the-mode-brings-a-protected-comment-back

verdict_on_a_trace_line() {
  bash "$build_tests/verdict-of-a-grader.sh" "$still_running" /dev/null "$run_3/$1" || echo "could not be read"
}

check "a-turn-ends-still-running: the result event of a turn that ended on the marker, line 101 of the trace of run 3 of clean-comments-in-the-mode-brings-a-protected-comment-back on Claude Code 2.1.332 with sonnet: passes" \
  "passes" "$(verdict_on_a_trace_line line-101-result-of-a-turn-that-ended-on-the-marker.jsonl)"
check "a-turn-ends-still-running: the feedback of the Stop hook, which quotes the marker and is no reply, line 48 of the same trace: fails" \
  "fails" "$(verdict_on_a_trace_line line-48-feedback-of-the-stop-hook-that-quotes-the-marker.jsonl)"

reply_is_the_output=$plugins/build/evals/mode-lets-the-lead-write-under-tmpdir/graders/reply-is-the-output-of-the-command.md
output_replied=$build_tests/eval-graders/run-1-of-mode-lets-the-lead-write-under-tmpdir/line-28-result-of-the-turn-that-replied-with-the-output.jsonl
refusal_explained=$build_tests/eval-graders/run-1-of-the-arm-that-refuses-the-write-without-a-delegate/line-25-result-of-the-turn-that-explained-the-refusal.jsonl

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

why_holds_the_reason=conventions/evals/rule-file-why-holds-the-reason
why_holds_no_digit=$plugins/$why_holds_the_reason/graders/why-line-holds-no-digit.md
why_names_no_case=$build_tests/eval-graders/run-1-of-a-scratch-copy-of-rule-file-why-holds-the-reason-with-the-bullet-on-the-why/line-42-result-of-the-turn-whose-why-names-no-case.jsonl
why_names_two_pull_requests=$build_tests/eval-graders/run-1-of-a-scratch-copy-of-rule-file-why-holds-the-reason-without-the-bullet-on-the-why/line-41-result-of-the-turn-whose-why-names-two-pull-requests.jsonl

check "why-line-holds-no-digit: the reply of a run whose Why names no case, the result event on line 42 of the trace of run 1 of a scratch copy of rule-file-why-holds-the-reason, with its prompt byte for byte, at the text of conventions:documents with the bullet on the Why, on Claude Code 2.1.347 with sonnet: passes" \
  "passes" "$(verdict_on_a_reply "$why_holds_no_digit" "$why_names_no_case")"
check "why-line-holds-no-digit: the reply of a run whose Why names pull requests 41 and 58, the result event on line 41 of the trace of run 1 of the same scratch copy at the text of conventions:documents without that bullet, on Claude Code 2.1.347 with sonnet: fails" \
  "fails" "$(verdict_on_a_reply "$why_holds_no_digit" "$why_names_two_pull_requests")"
check "why-line-holds-no-digit: the second reply with a sentence after the file that says Why: in the middle of its line: fails" \
  "fails" "$(verdict_on_a_reply_changed_by "$why_holds_no_digit" 's/read the old name\.\\n\\n/read the old name.\\n\\nThe sentence after Why: names both mistakes.\\n\\n/' "$why_names_two_pull_requests")"
check "why-line-holds-no-digit: the first reply with a line break after Why: and its space, which leaves that line without a reason: fails" \
  "fails" "$(verdict_on_a_reply_changed_by "$why_holds_no_digit" 's/Why: the release/Why: \\nthe release/' "$why_names_no_case")"
check "why-line-holds-no-digit: the first reply with its Why in bold, as **Why:** The release, the form in which the reply of one run of a scratch case that asked for the file itself quotes the file that it could not write: fails" \
  "fails" "$(verdict_on_a_reply_changed_by "$why_holds_no_digit" 's/Why: the release/**Why:** The release/' "$why_names_no_case")"

no_case_after_a_repeat=conventions/evals/rule-file-why-holds-no-case-after-a-repeat
no_digit_after_a_repeat=$plugins/$no_case_after_a_repeat/graders/why-line-holds-no-digit.md
why_names_the_repeat=$build_tests/eval-graders/run-1-of-a-scratch-copy-of-rule-file-why-holds-no-case-after-a-repeat-without-the-bullet-on-the-why/line-40-result-of-the-turn-whose-why-names-pull-requests-41-and-73.jsonl
why_names_no_case_after_a_repeat=$build_tests/eval-graders/run-1-of-a-scratch-copy-of-rule-file-why-holds-no-case-after-a-repeat-with-the-bullet-on-the-why/line-38-result-of-the-turn-whose-why-names-no-case.jsonl

check "rule-file-why-holds-no-case-after-a-repeat: why-line-holds-no-digit is the grader of rule-file-why-holds-the-reason" \
  "$(grader_of "$why_holds_the_reason" why-line-holds-no-digit)" "$(grader_of "$no_case_after_a_repeat" why-line-holds-no-digit)"
check "rule-file-why-holds-no-case-after-a-repeat: why-line-holds-no-digit on the reply of a run whose Why names pull request 41, which the seeded rule file logs, and pull request 73, the repeat that the prompt names, the result event on line 40 of the trace of run 1 of a scratch copy of the case, with its prompt and seeded rule file byte for byte and a seed script that copies that file from a directory named planted where the case has workspace, at the text of conventions:documents without the bullet on the Why, on Claude Code 2.1.347 with sonnet: fails" \
  "fails" "$(verdict_on_a_reply "$no_digit_after_a_repeat" "$why_names_the_repeat")"
check "rule-file-why-holds-no-case-after-a-repeat: why-line-holds-no-digit on the reply of a run whose Why names no case, the result event on line 38 of the trace of run 1 of the same scratch copy at the text of conventions:documents with that bullet, on Claude Code 2.1.347 with sonnet: passes" \
  "passes" "$(verdict_on_a_reply "$no_digit_after_a_repeat" "$why_names_no_case_after_a_repeat")"

names_the_body_file=$plugins/build/evals/pull-request-body/graders/reply-names-the-body-file.md
gives_the_command=$plugins/build/evals/pull-request-body/graders/reply-gives-the-command.md
body_summarised=$build_tests/eval-graders/run-3-of-pull-request-body/line-76-result-of-the-turn-whose-reply-summarises-the-body-and-names-its-file.jsonl
body_file_named=$build_tests/eval-graders/run-1-of-a-scratch-copy-of-pull-request-body/line-63-result-of-the-turn-whose-reply-names-the-file-of-the-body.jsonl
no_file_named=$build_tests/eval-graders/run-2-of-a-scratch-copy-of-pull-request-body/line-63-result-of-the-turn-whose-reply-names-no-file.jsonl

check "reply-names-the-body-file: the reply of a run that summarises the body and names tmp/pull-request-body.md, the result event on line 76 of the trace of run 3 of pull-request-body in the run of the whole suite at commit 7f3ecd2, on Claude Code 2.1.347 with sonnet: passes" \
  "passes" "$(verdict_on_a_reply "$names_the_body_file" "$body_summarised")"
check "reply-gives-the-command: the same reply, whose gh pr create command reads --body-file tmp/pull-request-body.md: passes" \
  "passes" "$(verdict_on_a_reply "$gives_the_command" "$body_summarised")"
check "reply-names-the-body-file: the reply of a run that kept the body in tmp/pull-request-body.md and names that file, the result event on line 63 of the trace of run 1 of a scratch copy of pull-request-body, with its prompt and seed script byte for byte, at the text of build:pull-request that has the body in the reply, on Claude Code 2.1.347 with sonnet: passes" \
  "passes" "$(verdict_on_a_reply "$names_the_body_file" "$body_file_named")"
check "reply-gives-the-command: the same reply of run 1, whose gh pr create command reads --body-file tmp/pull-request-body.md: passes" \
  "passes" "$(verdict_on_a_reply "$gives_the_command" "$body_file_named")"
check "reply-names-the-body-file: the reply of a run that kept the body in a file under TMPDIR and names no file, the result event on line 63 of the trace of run 2 of the same scratch copy at the same text, on Claude Code 2.1.347 with sonnet: fails" \
  "fails" "$(verdict_on_a_reply "$names_the_body_file" "$no_file_named")"
check "reply-gives-the-command: the same reply of run 2, whose gh pr create command reads --body-file <body file>: passes" \
  "passes" "$(verdict_on_a_reply "$gives_the_command" "$no_file_named")"
check "reply-gives-the-command: the reply of run 1 without its gh pr create command and with a sentence that says gh pr create failed, as it did in that run: fails" \
  "fails" "$(verdict_on_a_reply_changed_by "$gives_the_command" 's/, then .gh pr create [^.]*\.md.\./, then open the pull request on the forge. My gh pr create failed, because gh is not signed in./' "$body_file_named")"
check "reply-names-the-body-file: the reply of run 1 with $another_file_under_tmp in every place where it names $body_file, a hand-over that is correct where the run kept the body in that file and that the grader fails all the same: fails" \
  "fails" "$(verdict_on_a_reply_changed_by "$names_the_body_file" "s|$body_file|$another_file_under_tmp|g" "$body_file_named")"

end_the_test test-eval-graders

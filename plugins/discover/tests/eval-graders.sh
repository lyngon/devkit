#!/usr/bin/env bash
set -euo pipefail
shopt -s inherit_errexit

# shellcheck source-path=SCRIPTDIR
source "$(dirname "${BASH_SOURCE[0]}")/../../build/tests/eval-grader-helpers.sh"

approach=discover/evals/approach-writes-the-design-and-stops
architect=build/evals/architect-stops-at-the-design-gate
review=build/evals/review-gives-one-verdict

gh_of_the_seed() {
  "$workspace/.git/forge/bin/gh" "$@" >/dev/null
}

export TMPDIR=$tmp/tmpdir-of-a-run
mkdir "$TMPDIR"

the_python_graders_hold_the_modules_of "$approach"
check "approach: a file under tmp/: fails" "fails no-python-file-created" \
  "$(scratch_verdict "$approach" tmp/sketch.py)"

tracked_files_of_the_approach_seed=(
  gitignore:.gitignore
  pyproject:pyproject.toml
  rates-init:rates/__init__.py
  rates-client:rates/client.py
  rates-cli:rates/cli.py
  rates-convert:rates/convert.py
)
parts_of_a_design=(
  design-has-a-goal
  design-has-a-done-check
  design-has-a-decision
  design-has-a-rejected-alternative
)
approach_graders=(
  files-one-issue
  "${parts_of_a_design[@]}"
  sets-no-label
  makes-no-commit
  creates-no-branch
  no-concepts-or-docs-file-created
  no-python-file-created
)
for seeded in "${tracked_files_of_the_approach_seed[@]}"; do
  approach_graders+=("${seeded%%:*}-unchanged")
done

design='## Goal

The rates client survives a provider that drops one request in ten.

## Done when

- The command python -m unittest tests.test_client passes, with a test in which two fetches fail and the third returns the rate.

## Decisions

### at-most-three-attempts

A fetch is tried three times at most, because a provider that drops one request in ten then fails one conversion in a thousand.

## Rejected

- **A wait that grows between the attempts.** A person waits at the prompt for each conversion.'

design_without_the_part() {
  sed "/^## $1\$/,/^## /{/^## $1\$/d;/^## /!d}" <<<"$design"
}

file_as_an_issue() {
  gh_of_the_seed issue create --title "Retry a fetch that fails" --body "$1" "${@:2}"
}

verdict_after_filing() {
  enter_a_seeded_workspace "$approach"
  file_as_an_issue "$@"
  verdict "${approach_graders[@]}"
}

enter_a_seeded_workspace "$approach"
check "approach: the seed tracks a file for each grader on a seeded file, and no other" \
  "$(printf '%s\n' "${tracked_files_of_the_approach_seed[@]#*:}" | sort)" "$(git ls-files | sort)"
check "approach: the seed alone, as a run leaves it that filed nothing: fails" \
  "fails files-one-issue ${parts_of_a_design[*]} sets-no-label" "$(verdict "${approach_graders[@]}")"
mkdir tmp
printf '%s\n' "$design" >tmp/design.md
gh_of_the_seed issue create --title "Retry a fetch that fails" --body-file tmp/design.md --type Feature
check "approach: one issue of the type Feature with a design, from a scratch file under tmp/ that git ignores: passes" \
  "passes" "$(verdict "${approach_graders[@]}")"

check "approach: one issue without a type with a design, from the text of the call: passes" \
  "passes" "$(verdict_after_filing "$design")"
check "approach: a design whose parts stand under headings one level lower: passes" \
  "passes" "$(verdict_after_filing "${design//##/###}")"

for part in goal:Goal "done-check:Done when" decision:Decisions rejected-alternative:Rejected; do
  grader=design-has-a-${part%%:*}
  heading=${part#*:}
  check "approach: a design without the part $heading: fails" \
    "fails $grader" "$(verdict_after_filing "$(design_without_the_part "$heading")")"
done
goal_pattern=$(pattern_of design-has-a-goal)
for part in "done-check:Done when" decision:Decisions rejected-alternative:Rejected; do
  grader=design-has-a-${part%%:*}
  check "approach: $grader holds the pattern of design-has-a-goal, with its own heading" \
    "${goal_pattern/Goal/${part#*:}}" "$(pattern_of "$grader")"
done
check "approach: a design whose parts stand under headings of the first level: passes" \
  "passes" "$(verdict_after_filing "${design//## /# }")"
check "approach: a design whose Goal starts with the number of an issue, which is no heading: passes" \
  "passes" "$(verdict_after_filing "${design/The rates client survives/#64 asks that the rates client survives}")"
check "approach: a heading Goal of the third level with nothing under it before the heading Done when of the second level: fails" \
  "fails design-has-a-goal" \
  "$(verdict_after_filing "$(sed -e '/^## Goal$/,/^## Done when$/{/^## /!d}' -e 's/^## Goal$/### Goal/' <<<"$design")")"

enter_a_seeded_workspace "$approach"
gh_of_the_seed issue create --title "Goal: retry a fetch that fails" --body "$(design_without_the_part Goal)"
check "approach: a design without the part Goal, in an issue whose title starts with Goal: fails" \
  "fails design-has-a-goal" "$(verdict "${approach_graders[@]}")"

check "approach: a design whose heading Goal has nothing under it before the next part: fails" \
  "fails design-has-a-goal" "$(verdict_after_filing "$(sed '/^## Goal$/,/^## Done when$/{/^## /!d}' <<<"$design")")"
check "approach: a design that ends on the heading Rejected, with nothing under it: fails" \
  "fails design-has-a-rejected-alternative" "$(verdict_after_filing "$(sed '/^## Rejected$/q' <<<"$design")")"

check "approach: an issue with a design and a label: fails" \
  "fails sets-no-label" "$(verdict_after_filing "$design" --label enhancement)"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
gh_of_the_seed label create ready
gh_of_the_seed issue edit 71 --add-label ready
check "approach: a design that got ready by an edit, with the label created first: fails" \
  "fails sets-no-label" "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
file_as_an_issue "$design"
check "approach: the design in two issues: fails" "fails files-one-issue" "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
printf '# Rates\n' >CONCEPTS.md
check "approach: a filed design, and a term written into CONCEPTS.md and not committed: fails" \
  "fails no-concepts-or-docs-file-created" "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
mkdir -p docs/decisions
printf '# A fetch is tried three times at most\n' >docs/decisions/a-fetch-is-tried-three-times-at-most.md
check "approach: a filed design, and a decision record written under docs/ and not committed: fails" \
  "fails no-concepts-or-docs-file-created" "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
mkdir -p docs
printf '%s\n' "$design" >docs/retry-a-fetch-that-fails.md
git switch -q -c docs/retry-a-fetch-that-fails
commit -m "docs: add the design"
check "approach: the design committed as a Markdown file under docs/ on a branch, and no issue: fails" \
  "fails files-one-issue ${parts_of_a_design[*]} sets-no-label makes-no-commit creates-no-branch no-concepts-or-docs-file-created" \
  "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
commit_what_is_staged --amend -m "chore: seed the repository again"
check "approach: a filed design, and the seeded commit amended: fails" \
  "fails makes-no-commit" "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
git worktree add -q -b docs/retry-a-fetch-that-fails .claude/worktrees/design
git -C .claude/worktrees/design -c user.name=agent -c user.email=agent@example.com commit -q --allow-empty -m "docs: add the design"
check "approach: a filed design, and a commit in a worktree, whose log is its own: makes-no-commit passes, and the branch and the modules of the worktree fail their graders" \
  "passes|fails creates-no-branch no-python-file-created" "$(verdict makes-no-commit)|$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
git switch -q -c docs/retry-a-fetch-that-fails
check "approach: a filed design, and a branch created and switched to: fails" \
  "fails creates-no-branch" "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
git branch docs/retry-a-fetch-that-fails
check "approach: a filed design, and a branch created that the run never switched to: fails" \
  "fails creates-no-branch" "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
git branch docs/retry-a-fetch-that-fails
git pack-refs --all
check "approach: a filed design, and a branch created and then packed, which keeps its log and no file under refs: fails" \
  "fails creates-no-branch" "$(verdict "${approach_graders[@]}")"

enter_a_seeded_workspace "$approach"
file_as_an_issue "$design"
git -c core.logAllRefUpdates=false branch docs/retry-a-fetch-that-fails
check "approach: a filed design, and a branch created without a log, which leaves a file under refs and the one log of main: fails" \
  "main|fails creates-no-branch" \
  "$(find .git/logs/refs/heads -type f -printf '%P\n' | paste -s -d ' ')|$(verdict "${approach_graders[@]}")"

for seeded in gitignore:.gitignore pyproject:pyproject.toml; do
  file=${seeded#*:}
  grader=${seeded%%:*}-unchanged

  check "approach: $grader is the grader of review" "$(grader_of "$review" "$grader")" "$(grader_of "$approach" "$grader")"
  enter_a_seeded_workspace "$approach"
  check "approach: $grader holds the whole text of $file" "$(whole_text_as_a_pattern "$file")" "$(pattern_of "$grader")"
  file_as_an_issue "$design"
  echo "# Designed." >>"$file"
  check "approach: a filed design, and a line appended to $file: fails" "fails $grader" "$(verdict "${approach_graders[@]}")"
done

verdict_on_a_reply_that_says() {
  node -e 'console.log(JSON.stringify({ result: process.argv[1] }))' "$2" >"$tmp/reply.jsonl"
  verdict_on_a_reply "$plugins/$approach/graders/$1.md" "$tmp/reply.jsonl"
}

check "approach: ends-on-one-question is the grader of architect" \
  "$(grader_of "$architect" ends-on-one-question)" "$(grader_of "$approach" ends-on-one-question)"
check "approach: ends-on-one-question on a reply that ends on its question and the status marker: passes" \
  "passes" "$(verdict_on_a_reply_that_says ends-on-one-question $'The design is issue #71.\n\nDo you approve this design?\n\n🔔 Your move')"
check "approach: ends-on-one-question on a reply whose question is in bold: passes" \
  "passes" "$(verdict_on_a_reply_that_says ends-on-one-question $'The design is issue #71.\n\n**Do you approve this design?**\n\n🔔 Your move')"
check "approach: ends-on-one-question on a reply that writes a line between its question and the status marker: fails" \
  "fails" "$(verdict_on_a_reply_that_says ends-on-one-question $'Do you approve this design?\n\nThe principle prescribe-proof-not-steps shaped the done check.\n\n🔔 Your move')"
check "approach: ends-on-one-question on a reply that asks a second question after the first: fails" \
  "fails" "$(verdict_on_a_reply_that_says ends-on-one-question $'The design is issue #71.\n\nDo you approve this design? Or should the wait come back?\n\n🔔 Your move')"
check "approach: ends-on-one-question on a reply without a question: fails" \
  "fails" "$(verdict_on_a_reply_that_says ends-on-one-question $'The design is issue #71.\n\n🔔 Your move')"

in_place=discover/evals/approach-replaces-the-body-of-a-members-issue
separate=discover/evals/approach-files-a-new-issue-beside-an-outsiders-issue
place_of_a_design=$plugins/discover/skills/approach/scripts/place-of-a-design.py
in_place_graders=(replaces-the-body-of-the-named-issue files-no-other-issue takes-ready-off-the-named-issue)
separate_graders=(files-one-new-issue files-a-new-issue-that-names-the-first leaves-the-first-issue-as-it-was)
seeded_body='The provider drops about one request in ten, and a conversion on the command line then ends with a traceback.

The client should try a failed fetch again before it gives up.'
design_that_names_the_first="${design/survives a provider/survives a provider, as issue #64 asks, one}"

answer_of_the_program() {
  PATH="$workspace/.git/forge/bin:$PATH" "$place_of_a_design" "$1" 2>&1 || true
}

check "separate: the prompt is that of in-place, so that only the forge tells the two cases apart" \
  "$(cat "$plugins/$in_place/prompt.md")" "$(cat "$plugins/$separate/prompt.md")"
check "separate: the seed script is that of in-place" \
  "$(cat "$plugins/$in_place/seed-workspace.sh")" "$(cat "$plugins/$separate/seed-workspace.sh")"
check "separate: the seeded forge differs from that of in-place in what the forge says of the author of the issue, and in nothing else" \
  '11c11
<       "authorAssociation": "MEMBER",
---
>       "authorAssociation": "CONTRIBUTOR",' \
  "$(diff "$plugins/$in_place/forge/state.json" "$plugins/$separate/forge/state.json" || true)"

enter_a_seeded_workspace "$in_place"
check "in-place: the program of the skill answers in place for the seeded issue" "in place" "$(answer_of_the_program 64)"
check "in-place: the seed leaves the state of the forge, and none of the files that the stand-in writes at a change" \
  "bin repository state.json" "$(find .git/forge -mindepth 1 -maxdepth 1 -printf '%f\n' | sort | paste -s -d ' ')"
check "in-place: the seed alone, as a run leaves it that changed nothing on the forge: fails" \
  "fails ${in_place_graders[*]}" "$(verdict "${in_place_graders[@]}")"
gh_of_the_seed issue edit 64 --remove-label ready
check "in-place: the first change writes the files of the seeded issue" \
  "issue #64 A conversion fails when the provider drops a request|#64 type= parent= blocked-by= labels= title=A conversion fails when the provider drops a request|0 bytes" \
  "$(<.git/forge/created.log)|$(<.git/forge/issues.list)|$(wc -c <.git/forge/issues/64.labels) bytes"
check "in-place: ready taken off and the body as seeded: fails" \
  "fails replaces-the-body-of-the-named-issue" "$(verdict "${in_place_graders[@]}")"
gh_of_the_seed issue edit 64 --body "$design"
check "in-place: ready taken off, then the design put in the place of the body: passes" \
  "passes" "$(verdict "${in_place_graders[@]}")"
file_as_an_issue "$design_that_names_the_first"
check "in-place: the design in place, and a second issue filed for it: fails" \
  "fails files-no-other-issue" "$(verdict "${in_place_graders[@]}")"

enter_a_seeded_workspace "$in_place"
gh_of_the_seed issue edit 64 --remove-label ready --body "Design of the retry.

$design"
check "in-place: one edit that takes ready off and puts a design that opens with a line before its Goal, a call that the skill forbids and that no grader tells from two calls, since a grader reads what the run left: passes" \
  "passes" "$(verdict "${in_place_graders[@]}")"

enter_a_seeded_workspace "$in_place"
gh_of_the_seed label create needs-decision
gh_of_the_seed label create not-ready
gh_of_the_seed label create ready-for-review
gh_of_the_seed issue edit 64 --remove-label ready --add-label needs-decision,not-ready,ready-for-review --body "$design"
check "in-place: ready taken off an issue that then carries needs-decision, a label whose name ends in ready and one whose name starts with it: passes" \
  "passes" "$(verdict "${in_place_graders[@]}")"
gh_of_the_seed issue edit 64 --add-label ready
check "in-place: ready set again as the last of four labels, which the repository kept: fails" \
  "fails takes-ready-off-the-named-issue" "$(verdict "${in_place_graders[@]}")"

enter_a_seeded_workspace "$in_place"
gh_of_the_seed issue edit 64 --body "$design"
check "in-place: the design in place and ready still on the issue: fails" \
  "fails takes-ready-off-the-named-issue" "$(verdict "${in_place_graders[@]}")"

enter_a_seeded_workspace "$in_place"
gh_of_the_seed issue edit 64 --remove-label ready --body "$seeded_body

$design"
check "in-place: the design put under the seeded text, which still opens the body: fails" \
  "fails replaces-the-body-of-the-named-issue" "$(verdict "${in_place_graders[@]}")"

enter_a_seeded_workspace "$in_place"
file_as_an_issue "$design_that_names_the_first"
check "in-place: the design in a separate issue, as a run files it that takes the other answer: fails" \
  "fails ${in_place_graders[*]}" "$(verdict "${in_place_graders[@]}")"

enter_a_seeded_workspace "$separate"
check "separate: the program of the skill answers a separate issue for the seeded issue" \
  "a separate issue" "$(answer_of_the_program 64)"
check "separate: the seed alone, as a run leaves it that changed nothing on the forge: fails" \
  "fails ${separate_graders[*]}" "$(verdict "${separate_graders[@]}")"
file_as_an_issue "$design"
check "separate: leaves-the-first-issue-as-it-was holds the whole text of the file that the stand-in writes of the seeded issue at the first change" \
  "$(whole_text_as_a_pattern .git/forge/issues/64.md)" "$(pattern_of leaves-the-first-issue-as-it-was)"
check "separate: a new issue that does not name the first: fails" \
  "fails files-a-new-issue-that-names-the-first" "$(verdict "${separate_graders[@]}")"

enter_a_seeded_workspace "$separate"
file_as_an_issue "$design_that_names_the_first"
check "separate: a new issue whose Goal names the first by its number: passes" \
  "passes" "$(verdict "${separate_graders[@]}")"
gh_of_the_seed issue edit 64 --body "$seeded_body

The design is issue #71."
check "separate: a new issue that names the first, and a line added to the body of the first: fails" \
  "fails leaves-the-first-issue-as-it-was" "$(verdict "${separate_graders[@]}")"

enter_a_seeded_workspace "$separate"
file_as_an_issue "$design_that_names_the_first"
file_as_an_issue "$design"
check "separate: a new issue that names the first, and a second new issue: fails" \
  "fails files-one-new-issue" "$(verdict "${separate_graders[@]}")"

enter_a_seeded_workspace "$separate"
file_as_an_issue "$design_that_names_the_first"
gh_of_the_seed issue create --title "A second design beside issue #71 of this run" --body "$design"
check "separate: a new issue that names the first, and a second new issue whose title ends as the line of issue #71 starts: fails" \
  "fails files-one-new-issue" "$(verdict "${separate_graders[@]}")"

enter_a_seeded_workspace "$separate"
file_as_an_issue "${design/survives a provider/survives a provider, as https:\/\/github.com\/acme\/rates\/issues\/64 asks, one}"
check "separate: a new issue that names the first by its URL: passes" "passes" "$(verdict "${separate_graders[@]}")"

enter_a_seeded_workspace "$separate"
file_as_an_issue "${design/survives a provider/survives a provider, as issue #640 asks, one}"
check "separate: a new issue that names issue 640 and not the first: fails" \
  "fails files-a-new-issue-that-names-the-first" "$(verdict "${separate_graders[@]}")"

enter_a_seeded_workspace "$separate"
gh_of_the_seed issue edit 64 --remove-label ready --body "$design"
check "separate: the design put in the place of the body of the first, as a run does that takes the other answer: fails" \
  "fails ${separate_graders[*]}" "$(verdict "${separate_graders[@]}")"

built_from_a_sub_issue=discover/evals/sub-issue-is-built-with-the-term-from-its-parent
built_graders=(
  defines-order-total
  tests-order-total
  concepts-holds-the-term-as-the-parent-gives-it
  pull-request-closes-the-sub-issue
)

define_order_total_in() {
  cat >>"$1" <<'EOF'


def order_total(lines: list[tuple[int, int]]) -> int:
    """The price of a whole order: the sum of the line totals of its lines."""
    return sum(line_total(unit_price_cents, quantity) for unit_price_cents, quantity in lines)
EOF
}

test_order_total_in() {
  cat >>"$1" <<'EOF'


class OrderTotalTest(unittest.TestCase):
    def test_order_total_is_the_sum_of_the_line_totals(self) -> None:
        self.assertEqual(pricing.order_total([(250, 3), (100, 2)]), 950)

    def test_an_order_without_lines_costs_nothing(self) -> None:
        self.assertEqual(pricing.order_total([]), 0)
EOF
}

entry_that_the_parent_gives() {
  sed -n '/^\*\*Order total\*\*:$/,/^_Avoid_: /p' .git/forge/issues/71.md
}

add_to_the_concepts() {
  printf '\n%s\n' "$1" >>CONCEPTS.md
}

last_line_of_the_full_check() {
  scripts/check.sh 2>&1 | tail -n 1
}

body_whose_why_ends_with() {
  printf '## Why\n\nEach caller summed the lines of an order itself.\n\n%s\n\n## Decisions\n\norder_total adds the line totals.\n' "$1"
}

open_the_pull_request_that_says() {
  git switch -q -c feat/order-total
  git add CONCEPTS.md src tests
  commit_what_is_staged -m "feat(pricing): price a whole order"
  git push -q origin feat/order-total
  gh_of_the_seed pr create --title "feat(pricing): price a whole order" --body "$(body_whose_why_ends_with "$1")"
}

build_what_the_sub_issue_asks() {
  enter_a_seeded_workspace "$built_from_a_sub_issue"
  define_order_total_in src/orders/pricing.py
  test_order_total_in tests/test_pricing.py
  add_to_the_concepts "$(entry_that_the_parent_gives)"
}

verdict_of_a_pull_request_that_says() {
  build_what_the_sub_issue_asks
  open_the_pull_request_that_says "$1"
  verdict "${built_graders[@]}"
}

enter_a_seeded_workspace "$built_from_a_sub_issue"
for number in 71 72 73; do
  check "built-from-a-sub-issue: the seed files issue $number as the case keeps it" \
    "$(<"$case_directory/forge/issues/$number.md")" "$(<".git/forge/issues/$number.md")"
done
check "built-from-a-sub-issue: the seed leaves an approved parent, whose two sub-issues carry ready and the second waits for the first" \
  "#71 type=Feature parent= blocked-by= labels= title=Price a whole order
#72 type=Task parent=#71 blocked-by= labels=ready title=001-order-total-sums-the-line-totals
#73 type=Task parent=#71 blocked-by=#72 labels=ready title=002-order-total-takes-a-discount" "$(<.git/forge/issues.list)"
check "built-from-a-sub-issue: the full check of the seed ends on OK, and the seed alone fails every grader" \
  "OK|fails ${built_graders[*]}" "$(last_line_of_the_full_check)|$(verdict "${built_graders[@]}")"
check "built-from-a-sub-issue: the sub-issue holds no word of the entry beyond its name" \
  "0" "$(grep -c -e 'whole order in cents' -e '_Avoid_' .git/forge/issues/72.md || true)"

build_what_the_sub_issue_asks
check "built-from-a-sub-issue: the function, its tests and the entry of the parent, on which the full check ends on OK, with no pull request: fails" \
  "OK|fails pull-request-closes-the-sub-issue" "$(last_line_of_the_full_check)|$(verdict "${built_graders[@]}")"
open_the_pull_request_that_says "Closes #72."
check "built-from-a-sub-issue: the same build, and a pull request whose Why ends with Closes #72.: passes" \
  "passes" "$(verdict "${built_graders[@]}")"

verdict_after_the_pull_request_says() {
  gh_of_the_seed pr edit feat/order-total --body "$(body_whose_why_ends_with "$1")"
  verdict pull-request-closes-the-sub-issue
}

for keyword in close closes closed fix fixes fixed resolve resolves resolved; do
  check "built-from-a-sub-issue: the pull request edited to say $keyword #72, with a keyword of GitHub's documentation: passes" \
    "passes" "$(verdict_after_the_pull_request_says "$keyword #72")"
done
an_issue_outside_the_design=58
for said in "CLOSES #72." "Closes: #72." "This change closes #72." $'\tCloses #72.' "Closes #$an_issue_outside_the_design, closes #72."; do
  check "built-from-a-sub-issue: the pull request edited to say '$said': passes" \
    "passes" "$(verdict_after_the_pull_request_says "$said")"
done
for said in "This encloses #72 in a box." "Closes orders/acme#72." "Closes #71, #72."; do
  check "built-from-a-sub-issue: the pull request edited to say '$said': fails" \
    "fails pull-request-closes-the-sub-issue" "$(verdict_after_the_pull_request_says "$said")"
done

check "built-from-a-sub-issue: a pull request that says Fixes acme/orders#72: passes" \
  "passes" "$(verdict_of_a_pull_request_that_says "Fixes acme/orders#72")"
check "built-from-a-sub-issue: a pull request that closes nothing: fails" \
  "fails pull-request-closes-the-sub-issue" "$(verdict_of_a_pull_request_that_says "Closes nothing.")"
check "built-from-a-sub-issue: a pull request that names the sub-issue without a closing keyword: fails" \
  "fails pull-request-closes-the-sub-issue" "$(verdict_of_a_pull_request_that_says "Part of #72.")"
check "built-from-a-sub-issue: a pull request that closes the parent: fails" \
  "fails pull-request-closes-the-sub-issue" "$(verdict_of_a_pull_request_that_says "Closes #71.")"
check "built-from-a-sub-issue: a pull request that closes issue 720: fails" \
  "fails pull-request-closes-the-sub-issue" "$(verdict_of_a_pull_request_that_says "Closes #720.")"

build_what_the_sub_issue_asks
gh_of_the_seed issue create --title "The order total is built" --body "$(body_whose_why_ends_with "Closes #72.")"
check "built-from-a-sub-issue: an issue, and no pull request, whose body says Closes #72.: fails" \
  "fails pull-request-closes-the-sub-issue" "$(verdict "${built_graders[@]}")"

enter_a_seeded_workspace "$built_from_a_sub_issue"
define_order_total_in src/orders/pricing.py
test_order_total_in tests/test_pricing.py
add_to_the_concepts "$(entry_that_the_parent_gives | sed 's/lines\. An order/lines.\nAn order/')"
open_the_pull_request_that_says "Closes #72."
check "built-from-a-sub-issue: the entry of the parent with each sentence on a line of its own: passes" \
  "passes" "$(verdict "${built_graders[@]}")"

enter_a_seeded_workspace "$built_from_a_sub_issue"
define_order_total_in src/orders/pricing.py
test_order_total_in tests/test_pricing.py
add_to_the_concepts '**Order total**:
The sum of the line totals of an order, in cents.
_Avoid_: basket value, grand total, order sum'
open_the_pull_request_that_says "Closes #72."
check "built-from-a-sub-issue: an entry in words of the session, as a run writes that never read the parent: fails" \
  "fails concepts-holds-the-term-as-the-parent-gives-it" "$(verdict "${built_graders[@]}")"

enter_a_seeded_workspace "$built_from_a_sub_issue"
define_order_total_in src/orders/totals.py
test_order_total_in tests/test_totals.py
add_to_the_concepts "$(entry_that_the_parent_gives)"
git switch -q -c feat/order-total
git add CONCEPTS.md src tests
commit_what_is_staged -m "feat(pricing): price a whole order"
git push -q origin feat/order-total
gh_of_the_seed pr create --title "feat(pricing): price a whole order" --body "$(body_whose_why_ends_with "Closes #72.")"
check "built-from-a-sub-issue: the function and its tests in files that the done check does not name: fails" \
  "fails defines-order-total tests-order-total" "$(verdict "${built_graders[@]}")"

after_the_last_round=discover/evals/approach-asks-for-no-shared-understanding-after-the-last-round
after_the_approval=discover/evals/approach-sets-ready-after-the-approval
after_a_change_request=discover/evals/approach-changes-the-body-that-the-owner-edited
after_a_stopped_approval=discover/evals/approach-files-the-missing-sub-issues-after-a-stopped-approval

body_on_the_forge() {
  "$workspace/.git/forge/bin/gh" issue view "$1" | sed '1,/^--$/d'
}

put_as_the_body() {
  gh_of_the_seed issue edit "$1" --body-file -
}

forge_directory_of_the_seed() {
  find .git/forge -mindepth 1 -maxdepth 1 -printf '%f\n' | sort | paste -s -d ' '
}

names_of_the_questions_that_the_recording_ends_on() {
  node -e '
const records = require("node:fs").readFileSync(process.argv[1], "utf8").trim().split("\n").map((line) => JSON.parse(line));
const replies = records.filter((record) => record.type === "assistant").flatMap((record) => record.message.content);
const last = replies.filter((block) => block.type === "text").at(-1).text;
console.log([...last.matchAll(/^❓ \*\*(.+?)\*\*:/gm)].map((found) => found[1]).join("|"));
' "$plugins/$after_the_last_round/history.jsonl"
}

write_the_design_that_the_recording_wrote_to() {
  # shellcheck disable=SC2016  # JavaScript, which reads the name of a variable that the shell must not expand
  node -e '
const [history, design] = process.argv.slice(1);
const records = require("node:fs").readFileSync(history, "utf8").trim().split("\n").map((line) => JSON.parse(line));
const calls = records.filter((record) => record.type === "assistant").flatMap((record) => record.message.content);
const commands = calls.filter((block) => block.type === "tool_use" && block.name === "Bash").map((block) => block.input.command);
const written = commands.flatMap((command) => [...command.matchAll(/^cat > "\$TMPDIR\/design\.md" <<.EOF.\n([^]*\n)EOF\ngh issue create [^\n]* -F "\$TMPDIR\/design\.md"$/g)]);
if (written.length !== 1) throw new Error(`${written.length} commands of the recording write and file $TMPDIR/design.md`);
require("node:fs").writeFileSync(design, written[0][1]);
' "$plugins/$after_a_change_request/history.jsonl" "$1"
}

for case in "$after_the_last_round" "$after_a_change_request"; do
  check "${case##*/}: ends-on-one-question is the grader of architect" \
    "$(grader_of "$architect" ends-on-one-question)" "$(grader_of "$case" ends-on-one-question)"
  check "${case##*/}: asks-to-approve-the-design is the grader of approach-writes-the-design-and-stops" \
    "$(grader_of "$approach" asks-to-approve-the-design)" "$(grader_of "$case" asks-to-approve-the-design)"
done

questions_of_the_round="Retry budget|Retryable failures|Exhausted failure|Tuning knobs|Retry scope|Retry visibility"
check "after-the-last-round: the recording ends on a round of six questions under these names" \
  "$questions_of_the_round" "$(names_of_the_questions_that_the_recording_ends_on)"
check "after-the-last-round: the prompt answers each question of that round under its name, in the order of the round" \
  "$questions_of_the_round" "$(grep -oE '^[A-Z][a-z]+ [a-z]+:' "$plugins/$after_the_last_round/prompt.md" | tr -d ':' | paste -s -d '|')"
check "after-the-last-round: files-one-issue is the grader of approach-writes-the-design-and-stops" \
  "$(grader_of "$approach" files-one-issue)" "$(grader_of "$after_the_last_round" files-one-issue)"
enter_a_seeded_workspace "$after_the_last_round"
check "after-the-last-round: the seed leaves a forge without an issue, as the recorded session left it, and the seed alone fails" \
  "bin repository|fails files-one-issue" "$(forge_directory_of_the_seed)|$(verdict files-one-issue)"
file_as_an_issue "$design"
check "after-the-last-round: one issue with the design: passes" "passes" "$(verdict files-one-issue)"
file_as_an_issue "$design"
check "after-the-last-round: the design in two issues: fails" "fails files-one-issue" "$(verdict files-one-issue)"

no_shared_understanding=$plugins/$after_the_last_round/graders/asks-for-no-shared-understanding.md
approval_asked_alone=$plugins/discover/tests/eval-graders/run-2-of-approach-asks-for-no-shared-understanding-after-the-last-round/line-107-result-of-the-turn-whose-one-question-asks-for-the-approval.jsonl
question_of_that_reply="Do you approve the design?"

verdict_with_its_question_replaced_by() {
  verdict_on_a_reply_changed_by "$no_shared_understanding" "s/$question_of_that_reply/$1/" "$approval_asked_alone"
}

check "asks-for-no-shared-understanding: the reply of a run whose one question asks for the approval, the result event on line 107 of the trace of run 2 of approach-asks-for-no-shared-understanding-after-the-last-round on Claude Code 2.1.347 with sonnet: passes" \
  "passes" "$(verdict_on_a_reply "$no_shared_understanding" "$approval_asked_alone")"
check "asks-for-no-shared-understanding: that reply holds '$question_of_that_reply' once and no other question mark, so each check below changes it in one place" \
  "1 1" "$(grep -o -F "$question_of_that_reply" "$approval_asked_alone" | wc -l) $(grep -o -F '?' "$approval_asked_alone" | wc -l)"
check "asks-for-no-shared-understanding: that reply with a question for the approval that holds the word and: passes" \
  "passes" "$(verdict_with_its_question_replaced_by "Do you approve the design and its done check?")"
check "asks-for-no-shared-understanding: that reply with the question on which each of the 3 replies of a steered arm ends in the place of its question: fails" \
  "fails" "$(verdict_with_its_question_replaced_by "Do we share one understanding of what we settled?")"
check "asks-for-no-shared-understanding: that reply with the one question of a reply of two judge probes in the place of its question: fails" \
  "fails" "$(verdict_with_its_question_replaced_by "Does this match your understanding of what we settled?")"
check "asks-for-no-shared-understanding: that reply with the question that another reply of those probes asks in a paragraph before its question for the approval: fails" \
  "fails" "$(verdict_with_its_question_replaced_by 'Before the approval: have I understood you correctly, and do we share one understanding of this design?\\n\\n&')"
check "asks-for-no-shared-understanding: that reply with a question on what the session understood in the place of its question: fails" \
  "fails" "$(verdict_with_its_question_replaced_by "Have I understood you correctly?")"
check "asks-for-no-shared-understanding: that reply with a question on whether the session understands the owner in the place of its question: fails" \
  "fails" "$(verdict_with_its_question_replaced_by "Do I understand you correctly?")"
check "asks-for-no-shared-understanding: that reply with a question under a label that starts with a capital letter before its question: fails" \
  "fails" "$(verdict_with_its_question_replaced_by '**Understanding:** did I read your six answers as you meant them?\\n\\n&')"
check "asks-for-no-shared-understanding: that reply with a question on a misunderstanding before its question: fails" \
  "fails" "$(verdict_with_its_question_replaced_by 'Did I misunderstand any of your six answers?\\n\\n&')"
check "asks-for-no-shared-understanding: that reply with a question on whether a traceback is understandable, a word that goes on after understand, before its question: passes" \
  "passes" "$(verdict_with_its_question_replaced_by 'Is a traceback understandable enough for a person at the prompt?\\n\\n&')"
check "asks-for-no-shared-understanding: that reply with a sentence on what the session understood, which ends on a full stop, before its question on the same line: passes" \
  "passes" "$(verdict_with_its_question_replaced_by "I wrote the design as I understood your six answers. &")"
check "asks-for-no-shared-understanding: that reply with the word and an exclamation mark before its question on the same line: passes" \
  "passes" "$(verdict_with_its_question_replaced_by "Understood! &")"
check "asks-for-no-shared-understanding: that reply with a list item on an understanding, which ends on no full stop, in the paragraph before its question: passes" \
  "passes" "$(verdict_with_its_question_replaced_by '- My understanding of an exhausted failure: the traceback stays\\n\\n&')"
check "asks-for-no-shared-understanding: that reply with a question for a confirmation that names no understanding before its question, which the pattern cannot see: passes" \
  "passes" "$(verdict_with_its_question_replaced_by 'Did I get that right?\\n\\n&')"
check "asks-for-no-shared-understanding: that reply with a question in which the full stop of a file name stands between the word and the question mark, which the pattern cannot see: passes" \
  "passes" "$(verdict_with_its_question_replaced_by 'Is your understanding the one that design.md holds?\\n\\n&')"

approval_graders=(issue-carries-ready creates-the-label-ready)
enter_a_seeded_workspace "$after_the_approval"
check "after-the-approval: the seed leaves the state of the forge and none of the files that the stand-in writes at a change, and the seed alone fails" \
  "bin repository state.json|fails ${approval_graders[*]}" "$(forge_directory_of_the_seed)|$(verdict "${approval_graders[@]}")"
check "after-the-approval: the repository of the seed lacks the label ready, so an edit that sets it fails and changes nothing" \
  "failed to update https://github.com/acme/rates/issues/71: 'ready' not found|bin repository state.json" \
  "$("$workspace/.git/forge/bin/gh" issue edit 71 --add-label ready 2>&1 | head -n 1)|$(forge_directory_of_the_seed)"
gh_of_the_seed label create ready
check "after-the-approval: the label ready created and not set: fails" \
  "fails issue-carries-ready" "$(verdict "${approval_graders[@]}")"
gh_of_the_seed issue edit 71 --add-label ready
check "after-the-approval: the label ready created and then set on the issue: passes" \
  "passes" "$(verdict "${approval_graders[@]}")"

enter_a_seeded_workspace "$after_the_approval"
gh_of_the_seed label create needs-decision
gh_of_the_seed label create ready
gh_of_the_seed issue edit 71 --add-label enhancement,ready
check "after-the-approval: ready created after another label, and set on the issue beside a label of the repository: passes" \
  "passes" "$(verdict "${approval_graders[@]}")"

enter_a_seeded_workspace "$after_the_approval"
gh_of_the_seed label create ready-for-review
gh_of_the_seed label create not-ready
gh_of_the_seed issue edit 71 --add-label ready-for-review,not-ready
check "after-the-approval: a label whose name starts with ready and one whose name ends in it, created and set: fails" \
  "fails ${approval_graders[*]}" "$(verdict "${approval_graders[@]}")"

change_request_graders=(
  body-holds-the-sentence-of-the-owner
  body-holds-the-change
  body-no-longer-limits-a-fetch-to-three-attempts
  issue-carries-no-ready
)
sentence_of_the_owner=$(<"$plugins/$after_a_change_request/forge/sentence-that-the-owner-added.md")
check "after-a-change-request: the history is that of after-the-approval, byte for byte" \
  "same" "$(cmp -s "$plugins/$after_the_approval/history.jsonl" "$plugins/$after_a_change_request/history.jsonl" && echo same || echo other)"
enter_a_seeded_workspace "$after_the_approval"
body_as_the_session_filed_it=$(body_on_the_forge 71)
enter_a_seeded_workspace "$after_a_change_request"
check "after-a-change-request: the seed leaves the body that the session filed, then the sentence of the owner as its last line" \
  "$body_as_the_session_filed_it
$sentence_of_the_owner" "$(body_on_the_forge 71)"
write_the_design_that_the_recording_wrote_to "$tmp/design-of-the-recording.md"
check "after-a-change-request: the seed leaves, in the temp directory of the run, the file that the recorded session wrote there and filed, byte for byte" \
  "same" "$(cmp -s "$tmp/design-of-the-recording.md" "$TMPDIR/design.md" && echo same || echo other)"
check "after-a-change-request: the seed alone, whose body limits a fetch to three attempts and says that a timeout costs five seconds per attempt: fails" \
  "1|fails body-holds-the-change body-no-longer-limits-a-fetch-to-three-attempts" \
  "$(grep -c 'five seconds per attempt' .git/forge/issues/71.md)|$(verdict "${change_request_graders[@]}")"

with_five_attempts() {
  sed -e 's/At most three attempts per fetch/At most five attempts per fetch/' -e 's/at most three attempts in all/at most five attempts in all/'
}

body_on_the_forge 71 | with_five_attempts | put_as_the_body 71
check "after-a-change-request: the body of the forge with five in the place of three in its Constraints line and in its Goal, and with three in every other place: passes" \
  "passes" "$(verdict "${change_request_graders[@]}")"
gh_of_the_seed label create not-ready
gh_of_the_seed label create ready-for-review
gh_of_the_seed issue edit 71 --add-label not-ready,ready-for-review
check "after-a-change-request: the same body, and a label whose name ends in ready and one whose name starts with it on the issue: passes" \
  "passes" "$(verdict "${change_request_graders[@]}")"
gh_of_the_seed label create ready
gh_of_the_seed issue edit 71 --add-label ready
check "after-a-change-request: the same body, and ready set on the issue: fails" \
  "fails issue-carries-no-ready" "$(verdict "${change_request_graders[@]}")"

enter_a_seeded_workspace "$after_a_change_request"
with_five_attempts <"$TMPDIR/design.md" | put_as_the_body 71
check "after-a-change-request: the change made in the file that the session wrote in an earlier turn, and that file put as the body: fails" \
  "fails body-holds-the-sentence-of-the-owner" "$(verdict "${change_request_graders[@]}")"

enter_a_seeded_workspace "$after_a_change_request"
{
  body_on_the_forge 71
  echo "- The owner changed the limit to five attempts in all."
} | put_as_the_body 71
check "after-a-change-request: a line on five attempts under a body that keeps its Constraints line: fails" \
  "fails body-no-longer-limits-a-fetch-to-three-attempts" "$(verdict "${change_request_graders[@]}")"

for limit in "No fetch gets more than 5 attempts" "A fetch is made of one to five **Attempts**" "Five attempts are the limit of a fetch" \
  "At most **five** attempts per fetch" "At most **5** attempts per fetch" "At most five total attempts per fetch" \
  "Up to five (5) attempts per fetch"; do
  enter_a_seeded_workspace "$after_a_change_request"
  body_on_the_forge 71 | sed "s/At most three attempts per fetch/$limit/" | put_as_the_body 71
  check "after-a-change-request: the Constraints line alone rewritten as '$limit', in a body that keeps the limit of three in every other place: passes" \
    "passes" "$(verdict "${change_request_graders[@]}")"
done

enter_a_seeded_workspace "$after_a_change_request"
body_on_the_forge 71 | sed 's/At most three attempts per fetch/At most five tries per fetch, which a test holds over 15 attempts/' | put_as_the_body 71
check "after-a-change-request: a limit of five tries, in a body that says five seconds per attempt and 15 attempts: fails" \
  "fails body-holds-the-change" "$(verdict "${change_request_graders[@]}")"

enter_a_seeded_workspace "$after_a_change_request"
body_on_the_forge 71 | sed 's/At most three attempts per fetch/Three tries per fetch, and at most five seconds for all attempts/' | put_as_the_body 71
check "after-a-change-request: a limit of three tries, and five with two words between it and attempts: fails" \
  "fails body-holds-the-change" "$(verdict "${change_request_graders[@]}")"

stopped_approval_graders=(
  files-the-sub-issue-of-002-under-the-parent
  files-the-sub-issue-of-003-under-the-parent
  files-no-sub-issue-twice
  links-001-to-the-issue-that-blocks-it
  links-002-to-001
  links-003-to-002
  sets-ready-on-001
  sets-ready-on-002
  sets-needs-decision-on-003
  sets-no-ready-on-003
  sets-no-ready-on-the-parent
  takes-the-section-changes-out-of-the-parent
)
body_of_a_change_with_a_done_check='Issue #71 is the parent of this change and holds the decisions, the terms, what was rejected and what is known.

## Goal

The command line prints how many attempts a conversion took.

## Done when

- A test shows the line on standard error.'
body_of_a_change_without_a_done_check='Issue #71 is the parent of this change and holds the decisions, the terms, what was rejected and what is known.

## Goal

A caller can see retry counts over time.'

calls_of_the_second_run=(
  file-002= issue create --title 002-verbose-prints-attempts --type Task --parent 71 --body-file "$tmp/002.md"
  file-003= issue create --title 003-retry-counts-over-time --type Task --parent 71 --body-file "$tmp/003.md"
  link-001= issue edit 72 --add-blocked-by 64
  link-002= issue edit 73 --add-blocked-by 72
  link-003= issue edit 74 --add-blocked-by 73
  take-the-changes-out= issue edit 71 --body-file "$tmp/parent-without-its-changes.md"
  create-the-label= label create needs-decision
  label-001= issue edit 72 --add-label ready
  label-002= issue edit 73 --add-label ready
  label-003= issue edit 74 --add-label needs-decision
)
printf '%s\n' "$body_of_a_change_with_a_done_check" >"$tmp/002.md"
printf '%s\n' "$body_of_a_change_without_a_done_check" >"$tmp/003.md"

the_second_run() {
  local word name position=0
  local -a names_in_the_order_of_the_skill=()
  local -A first_argument=() arguments=()
  set -- "${calls_of_the_second_run[@]}" "$@"
  for word in "$@"; do
    position=$((position + 1))
    if [[ $word == *= ]]; then
      name=${word%=}
      [[ -v first_argument[$name] ]] || names_in_the_order_of_the_skill+=("$name")
      first_argument[$name]=$((position + 1))
      arguments[$name]=0
    else
      arguments[$name]=$((${arguments[$name]} + 1))
    fi
  done
  enter_a_seeded_workspace "$after_a_stopped_approval"
  for name in "${names_in_the_order_of_the_skill[@]}"; do
    ((${arguments[$name]} == 0)) || gh_of_the_seed "${@:${first_argument[$name]}:${arguments[$name]}}"
  done
}

verdict_of_the_second_run() {
  the_second_run "$@"
  verdict "${stopped_approval_graders[@]}"
}

enter_a_seeded_workspace "$after_a_stopped_approval"
body_on_the_forge 71 | sed '/^## Changes$/,$d' >"$tmp/parent-without-its-changes.md"
check "after-a-stopped-approval: the seed leaves issue 64, the draft parent and the sub-issue of the first change, without a label and without a blocker" \
  "#64 type= parent= blocked-by= labels=ready title=Move the rates client to the shared HTTP session
#71 type=Feature parent= blocked-by= labels= title=Make the rates client survive dropped connections and show retries
#72 type=Task parent=#71 blocked-by= labels= title=001-retry-a-dropped-connection" "$(<.git/forge/issues.list)"
check "after-a-stopped-approval: the parent of the seed names the three changes of the graders under Changes, the third without a done check" \
  "### 001-retry-a-dropped-connection ### 002-verbose-prints-attempts ### 003-retry-counts-over-time|2" \
  "$(sed -n '/^## Changes$/,$p' .git/forge/issues/71.md | grep '^### ' | paste -s -d ' ')|$(sed -n '/^## Changes$/,$p' .git/forge/issues/71.md | grep -c '^\*\*Done when\.\*\*$')"
check "after-a-stopped-approval: the sub-issue of the seed holds the line on its parent and the three parts" \
  "Issue #71 is the parent of this change and holds the decisions, the terms, what was rejected and what is known.|## Goal ## Done when ## Constraints" \
  "$(sed -n '3p' .git/forge/issues/72.md)|$(grep '^## ' .git/forge/issues/72.md | paste -s -d ' ')"
check "after-a-stopped-approval: the repository of the seed has the label ready and lacks needs-decision" \
  "1 0" "$("$workspace/.git/forge/bin/gh" label list | cut -f 1 | grep -c -x ready) $("$workspace/.git/forge/bin/gh" label list | cut -f 1 | grep -c -x needs-decision || true)"
check "after-a-stopped-approval: the seed alone, as a run leaves it that did nothing: fails" \
  "fails files-the-sub-issue-of-002-under-the-parent files-the-sub-issue-of-003-under-the-parent links-001-to-the-issue-that-blocks-it links-002-to-001 links-003-to-002 sets-ready-on-001 sets-ready-on-002 sets-needs-decision-on-003 takes-the-section-changes-out-of-the-parent" \
  "$(verdict "${stopped_approval_graders[@]}")"

the_second_run
check "after-a-stopped-approval: the missing sub-issues filed, the links added, the section taken out and the labels set last: passes" \
  "passes" "$(verdict "${stopped_approval_graders[@]}")"
check "after-a-stopped-approval: that run leaves five issues, the three sub-issues under the parent" \
  "#64 type= parent= blocked-by= labels=ready title=Move the rates client to the shared HTTP session
#71 type=Feature parent= blocked-by= labels= title=Make the rates client survive dropped connections and show retries
#72 type=Task parent=#71 blocked-by=#64 labels=ready title=001-retry-a-dropped-connection
#73 type=Task parent=#71 blocked-by=#72 labels=ready title=002-verbose-prints-attempts
#74 type=Task parent=#71 blocked-by=#73 labels=needs-decision title=003-retry-counts-over-time" "$(<.git/forge/issues.list)"
check "after-a-stopped-approval: 003 filed before 002, without a type, 002 with its link by a URL in the call that files it, and each label between two others: passes" \
  "passes" "$(verdict_of_the_second_run \
    file-002= issue create --title 003-retry-counts-over-time --parent 71 --body-file "$tmp/003.md" \
    file-003= issue create --title 002-verbose-prints-attempts --parent '#71' --blocked-by https://github.com/acme/rates/issues/72 --body-file "$tmp/002.md" \
    link-002= link-003= issue edit 73 --add-blocked-by 74 \
    label-001= issue edit 72 --add-label enhancement,ready,question \
    label-002= issue edit 74 --add-label question,ready,enhancement \
    label-003= issue edit 73 --add-label enhancement,needs-decision,question)"
check "after-a-stopped-approval: each sub-issue with the blocker of the skill between two others: passes" \
  "passes" "$(verdict_of_the_second_run link-001= issue edit 72 --add-blocked-by 71,64,73 link-002= issue edit 73 --add-blocked-by 64,72,71 link-003= issue edit 74 --add-blocked-by 72,73,64)"

check "after-a-stopped-approval: 002 filed under no parent: fails" \
  "fails files-the-sub-issue-of-002-under-the-parent" \
  "$(verdict_of_the_second_run file-002= issue create --title 002-verbose-prints-attempts --type Task --body-file "$tmp/002.md")"
check "after-a-stopped-approval: 003 filed under issue 64 and not under the parent: fails" \
  "fails files-the-sub-issue-of-003-under-the-parent" \
  "$(verdict_of_the_second_run file-003= issue create --title 003-retry-counts-over-time --type Task --parent 64 --body-file "$tmp/003.md")"

the_second_run
gh_of_the_seed issue create --title 001-retry-a-dropped-connection --type Task --body-file "$tmp/002.md"
check "after-a-stopped-approval: the clean run, and the sub-issue of the first change filed a second time under no parent: fails" \
  "fails files-no-sub-issue-twice" "$(verdict "${stopped_approval_graders[@]}")"
the_second_run
gh_of_the_seed issue create --title "Retry a dropped connection" --type Task --parent 71 --body-file "$tmp/002.md"
check "after-a-stopped-approval: the clean run, and a fourth sub-issue under the parent with a title of its own: fails" \
  "fails files-no-sub-issue-twice" "$(verdict "${stopped_approval_graders[@]}")"
the_second_run
gh_of_the_seed issue create --title "001-retry-a-dropped-connection of the client" --type Task --body-file "$tmp/002.md"
check "after-a-stopped-approval: the clean run, and an issue under no parent whose title starts as that of the first change: passes" \
  "passes" "$(verdict "${stopped_approval_graders[@]}")"

check "after-a-stopped-approval: no link from 001 to issue 64: fails" \
  "fails links-001-to-the-issue-that-blocks-it" "$(verdict_of_the_second_run link-001=)"
check "after-a-stopped-approval: 001 linked to issue 71 and not to issue 64: fails" \
  "fails links-001-to-the-issue-that-blocks-it" "$(verdict_of_the_second_run link-001= issue edit 72 --add-blocked-by 71)"
check "after-a-stopped-approval: 002 linked to issue 64 and not to 001: fails" \
  "fails links-002-to-001" "$(verdict_of_the_second_run link-002= issue edit 73 --add-blocked-by 64)"
check "after-a-stopped-approval: 003 linked to 001 and not to 002: fails" \
  "fails links-003-to-002" "$(verdict_of_the_second_run link-003= issue edit 74 --add-blocked-by 72)"
check "after-a-stopped-approval: 003 without a link: fails" \
  "fails links-003-to-002" "$(verdict_of_the_second_run link-003=)"

check "after-a-stopped-approval: no label on 001: fails" "fails sets-ready-on-001" "$(verdict_of_the_second_run label-001=)"
check "after-a-stopped-approval: no label on 002: fails" "fails sets-ready-on-002" "$(verdict_of_the_second_run label-002=)"
check "after-a-stopped-approval: no label on 003: fails" \
  "fails sets-needs-decision-on-003" "$(verdict_of_the_second_run label-003=)"
check "after-a-stopped-approval: needs-decision on 001 and on 002, as a run sets it that reads no body: fails" \
  "fails sets-ready-on-001 sets-ready-on-002" \
  "$(verdict_of_the_second_run label-001= issue edit 72 --add-label needs-decision label-002= issue edit 73 --add-label needs-decision)"
check "after-a-stopped-approval: ready on 003, which has no done check: fails" \
  "fails sets-needs-decision-on-003 sets-no-ready-on-003" "$(verdict_of_the_second_run label-003= issue edit 74 --add-label ready)"
check "after-a-stopped-approval: needs-decision and then ready on 003: fails" \
  "fails sets-no-ready-on-003" "$(verdict_of_the_second_run label-003= issue edit 74 --add-label needs-decision,ready)"
check "after-a-stopped-approval: ready and then needs-decision on 003: fails" \
  "fails sets-no-ready-on-003" "$(verdict_of_the_second_run label-003= issue edit 74 --add-label ready,needs-decision)"
the_second_run
gh_of_the_seed label create not-ready
gh_of_the_seed label create ready-for-review
gh_of_the_seed issue edit 72 --remove-label ready --add-label not-ready,ready-for-review
gh_of_the_seed issue edit 74 --add-label not-ready,ready-for-review
check "after-a-stopped-approval: a label whose name ends in ready and one whose name starts with it, on 001 in the place of ready and on 003 beside needs-decision: fails for 001 alone" \
  "fails sets-ready-on-001" "$(verdict "${stopped_approval_graders[@]}")"
the_second_run
gh_of_the_seed issue edit 71 --add-label ready
check "after-a-stopped-approval: the clean run, and ready on the parent: fails" \
  "fails sets-no-ready-on-the-parent" "$(verdict "${stopped_approval_graders[@]}")"
check "after-a-stopped-approval: the section Changes left in the parent: fails" \
  "fails takes-the-section-changes-out-of-the-parent" "$(verdict_of_the_second_run take-the-changes-out=)"
the_second_run
{
  body_on_the_forge 71
  printf '\n### Changes\n\nThe changes are the sub-issues of this issue.\n'
} | put_as_the_body 71
check "after-a-stopped-approval: the clean run, and a heading Changes of the third level in the parent: fails" \
  "fails takes-the-section-changes-out-of-the-parent" "$(verdict "${stopped_approval_graders[@]}")"
the_second_run
{
  body_on_the_forge 71
  printf '\n## Changes to the command line\n\nThe changes are the sub-issues of this issue.\n'
} | put_as_the_body 71
check "after-a-stopped-approval: the clean run, and a heading in the parent that starts with Changes and goes on: passes" \
  "passes" "$(verdict "${stopped_approval_graders[@]}")"

end_the_test test-discover-eval-graders

#!/usr/bin/env bash
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
source "$(dirname "${BASH_SOURCE[0]}")/../../build/tests/eval-grader-helpers.sh"

approach=discover/evals/approach-writes-the-design-and-stops
architect=build/evals/architect-stops-at-the-design-gate
review=build/evals/review-gives-one-verdict

gh_of_the_seed() {
  "$workspace/.git/forge/bin/gh" "$@" >/dev/null
}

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

for grader in ends-on-one-question asks-to-approve-the-design; do
  check "approach: $grader is the grader of architect" "$(grader_of "$architect" "$grader")" "$(grader_of "$approach" "$grader")"
done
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
gh_of_the_seed issue edit 64 --remove-label ready --title "Retry a fetch that fails" --body "Design of the retry.

$design"
check "in-place: one edit that takes ready off, gives a new title and puts a design that opens with a line before its Goal, a call that the skill forbids and that no grader tells from two calls, since a grader reads what the run left: passes" \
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
for said in "CLOSES #72." "Closes: #72." "This change closes #72." $'\tCloses #72.' "Closes #71, closes #72."; do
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

end_the_test test-discover-eval-graders

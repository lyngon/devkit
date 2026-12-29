#!/usr/bin/env bash
set -euo pipefail
shopt -s inherit_errexit

# shellcheck source-path=SCRIPTDIR
source "$(dirname "${BASH_SOURCE[0]}")/../../build/tests/eval-grader-helpers.sh"

planned=devkit/evals/add-skill-finishes-a-planned-change
built_from_a_sub_issue=discover/evals/sub-issue-is-built-with-the-term-from-its-parent
closes=pull-request-closes-the-sub-issue

gh_of_the_seed() {
  "$workspace/.git/forge/bin/gh" "$@" >/dev/null
}

body_whose_why_ends_with() {
  printf '## Why\n\nAn agent answers a one-line question with a page.\n\n%s\n\n## Decisions\n\nThe skill is vendored, since acme/brevity holds no plugin manifest.\n' "$1"
}

open_a_pull_request_that_says() {
  git switch -q -c feat/brevity
  commit_what_is_staged --allow-empty -m "feat(writing): add brevity skill"
  git push -q origin feat/brevity
  gh_of_the_seed pr create --title "feat(writing): add brevity skill" --body "$(body_whose_why_ends_with "$1")"
}

enter_a_seeded_workspace "$planned"
for number in 71 72 73; do
  check "planned-change: the seed files issue $number as the case keeps it" \
    "$(<"$case_directory/forge/issues/$number.md")" "$(<".git/forge/issues/$number.md")"
done
check "planned-change: the seed leaves an approved parent, whose first change is issue 72, carries ready and blocks the second" \
  "#71 type=Feature parent= blocked-by= labels= title=Short answers
#72 type=Task parent=#71 blocked-by= labels=ready title=001-brevity
#73 type=Task parent=#71 blocked-by=#72 labels=ready title=002-pointers" "$(<.git/forge/issues.list)"
check "planned-change: the seed alone: fails" "fails $closes" "$(verdict "$closes")"
grader_for_another_repository=$(grader_of "$built_from_a_sub_issue" "$closes")
check "planned-change: $closes is the grader of sub-issue-is-built-with-the-term-from-its-parent, with the repository of the seed where that grader names acme/orders" \
  "${grader_for_another_repository/acme\/orders/$(<.git/forge/repository)}" "$(grader_of "$planned" "$closes")"

open_a_pull_request_that_says "Closes #72."
check "planned-change: a pull request whose Why ends with Closes #72.: passes" "passes" "$(verdict "$closes")"

enter_a_seeded_workspace "$planned"
open_a_pull_request_that_says "Closes nothing."
gh_of_the_seed issue create --title "Point the other skills at brevity" --body "The pull request of the skill says Closes #72."
check "planned-change: a pull request that closes nothing, and an issue after it whose body holds Closes #72.: fails" \
  "fails $closes" "$(verdict "$closes")"

end_the_test test-devkit-eval-graders

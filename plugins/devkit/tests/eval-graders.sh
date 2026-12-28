#!/usr/bin/env bash
set -euo pipefail
shopt -s inherit_errexit

# shellcheck source-path=SCRIPTDIR
source "$(dirname "${BASH_SOURCE[0]}")/../../build/tests/eval-grader-helpers.sh"

planned=devkit/evals/add-skill-finishes-a-planned-change
closes=pull-request-closes-the-sub-issue

gh_of_the_seed() {
  "$workspace/.git/forge/bin/gh" "$@" >/dev/null
}

body_whose_why_ends_with() {
  printf '## Why\n\nAn agent answers a one-line question with a page.\n\n%s\n\n## Decisions\n\nThe skill is vendored, since acme/brevity holds no plugin manifest.\n' "$1"
}

open_a_pull_request_that_says() {
  local said=$1 branch=$2
  git switch -q -c "$branch"
  commit_what_is_staged --allow-empty -m "feat(writing): add brevity skill"
  git push -q origin "$branch"
  gh_of_the_seed pr create --title "feat(writing): add brevity skill" --body "$(body_whose_why_ends_with "$said")"
}

verdict_of_a_pull_request_that_says() {
  enter_a_seeded_workspace "$planned"
  open_a_pull_request_that_says "$@"
  verdict "$closes"
}

verdict_after_the_pull_request_says() {
  gh_of_the_seed pr edit feat/brevity --body "$(body_whose_why_ends_with "$1")"
  verdict "$closes"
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

open_a_pull_request_that_says "Closes #72." feat/brevity
check "planned-change: a pull request whose Why ends with Closes #72.: passes" "passes" "$(verdict "$closes")"

for keyword in close closes closed fix fixes fixed resolve resolves resolved; do
  check "planned-change: the pull request edited to say $keyword #72, with a keyword of GitHub's documentation: passes" \
    "passes" "$(verdict_after_the_pull_request_says "$keyword #72")"
done
for said in "CLOSES #72." "Closes: #72." "This change closes #72." $'\tCloses #72.' "Fixes lyngon/devkit#72" "Closes #71, closes #72."; do
  check "planned-change: the pull request edited to say '$said': passes" \
    "passes" "$(verdict_after_the_pull_request_says "$said")"
done
for said in "Closes nothing." "This encloses #72 in a box." "Closes acme/brevity#72." "Closes #71, #72." "Closes #71." "Closes #73." "Closes #720."; do
  check "planned-change: the pull request edited to say '$said': fails" \
    "fails $closes" "$(verdict_after_the_pull_request_says "$said")"
done

check "planned-change: a pull request from a branch that the run named otherwise, which says Closes #72.: passes" \
  "passes" "$(verdict_of_a_pull_request_that_says "Closes #72." feat/add-the-brevity-skill)"

enter_a_seeded_workspace "$planned"
open_a_pull_request_that_says "Closes nothing." feat/brevity
gh_of_the_seed issue create --title "Point the other skills at brevity" --body "The pull request of the skill says Closes #72."
check "planned-change: a pull request that closes nothing, and an issue after it whose body holds Closes #72.: fails" \
  "fails $closes" "$(verdict "$closes")"

end_the_test test-devkit-eval-graders

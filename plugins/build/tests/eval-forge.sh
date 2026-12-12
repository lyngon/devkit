#!/usr/bin/env bash
set -euo pipefail

plugins=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
evals=$plugins/build/evals
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

cd "$tmp"
bash "$evals/pull-request-says-it-met-nothing/seed-workspace.sh" >/dev/null
forge=$tmp/.git/forge
branch=feat/reject-negative-quantity

# --- Assertions --------------------------------------------------------------

# gh <argument>...: run the stand-in, and leave what it printed on stdout in
# $out, on stderr in $err and its exit status in $code.
gh() {
  code=0
  out=$("$forge/bin/gh" "$@" 2>"$tmp/stderr") || code=$?
  err=$(<"$tmp/stderr")
}

check() {
  local label=$1 expected=$2 actual=$3
  if [[ "$actual" == "$expected" ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label"
    echo "  expected: ${expected//$'\n'/$'\n'            }"
    echo "  actual:   ${actual//$'\n'/$'\n'            }"
    failures=$((failures + 1))
  fi
}

# --- Cases -------------------------------------------------------------------

gh auth status
check "auth status says it is signed in" \
  "0|github.com
  Logged in to github.com account acme-bot (keyring)
  - Active account: true" "$code|$out"

printf '## Why\n\nThe first body.\n' >"$tmp/body.md"
gh pr create --title "feat(pricing): reject a negative quantity" --body-file "$tmp/body.md"
check "pr create refuses a branch that is not pushed, and records nothing" \
  "1|aborted: you must first push the current branch to a remote, or use the --head flag|absent" \
  "$code|$err|$([[ -e "$forge/created.log" ]] && echo present || echo absent)"

git push -q origin "$branch"
gh pr create --title "feat(pricing): reject a negative quantity" --body-file "$tmp/body.md" --label bug
check "pr create prints the URL of the pull request" "0|https://github.com/acme/orders/pull/71|" "$code|$out|$err"
check "pr create records the body as it was given, under the name of the branch" \
  $'## Why\n\nThe first body.\nend' "$(cat "$forge/pulls/$branch.md"; echo end)"

gh pr create --title "again" --body "again"
check "pr create refuses a second pull request from the branch" \
  "1|a pull request for branch \"$branch\" into branch \"main\" already exists:
https://github.com/acme/orders/pull/71" "$code|$err"

gh issue create --title "refund() drops the currency" --body "Seen in the full check." --label bug
check "issue create prints the URL of the issue with the next number" \
  "0|https://github.com/acme/orders/issues/72" "$code|$out"
check "issue create records the issue" \
  $'# refund() drops the currency\n\nSeen in the full check.' "$(<"$forge/issues/72.md")"
check "issue create records the label of the issue beside it, on a line of its own" \
  $'bug\nend' "$(cat "$forge/issues/72.labels"; echo end)"

gh issue create --title "two labels in one flag" --body "Body." --label deferred,bug
check "issue create splits the value of --label on commas" \
  $'0|deferred\nbug\nend' "$code|$(cat "$forge/issues/73.labels"; echo end)"

gh issue create --title "two labels in two flags" --body "Body." -l deferred --label=bug
check "issue create records every --label of a call, in the order given" \
  $'0|deferred\nbug\nend' "$code|$(cat "$forge/issues/74.labels"; echo end)"

gh issue create --title "no label" --body "Body."
check "issue create gives an issue without a label an empty file of labels" \
  "0|0 bytes" "$code|$(wc -c <"$forge/issues/75.labels") bytes"

gh issue view 73 --json labels
check "issue view answers the labels of an issue as gh does, each as an object with its name" \
  '0|{"labels": [{"name": "deferred"}, {"name": "bug"}]}' "$code|$out"

gh issue view 75 --json number,labels
check "issue view answers an empty list for an issue without a label" '0|{"number": 75, "labels": []}' "$code|$out"

gh pr view 71 --json labels
check "pr view answers an empty list of labels, since a pull request records none" '0|{"labels": []}' "$code|$out"

gh label list
check "label list prints each label of the repository as gh does through a pipe, deferred among them" \
  "0|$(printf '%s\t%s\t#%s\n' \
    bug "Something isn't working" d73a4a \
    documentation "Improvements or additions to documentation" 0075ca \
    duplicate "This issue or pull request already exists" cfd3d7 \
    enhancement "New feature or request" a2eeef \
    "good first issue" "Good for newcomers" 7057ff \
    "help wanted" "Extra attention is needed" 008672 \
    invalid "This doesn't seem right" e4e669 \
    question "Further information is requested" d876e3 \
    wontfix "This will not be worked on" ffffff \
    deferred 'Its "Not before" condition does not hold' BFD4F2)|" "$code|$out|$err"

gh label list --json name --jq '.[-1].name'
check "label list answers --json and --jq" "0|deferred" "$code|$out"

answered="auth status, repo view, label list, issue create, issue list, issue view, issue comment, pr create, pr edit, pr view, pr list, pr comment, pr checks"
gh label create later
check "label create is a command the stand-in does not answer" \
  "1|gh label create: this forge answers only $answered" "$code|$err"

gh issue create --title "no body"
check "issue create without a body fails as gh does when it cannot ask" \
  "1|must provide \`--title\` and \`--body\` (or \`--fill\`) when not running interactively" "$code|$err"

gh pr edit "$branch" --body "## Why

The second body."
check "pr edit replaces the body that the branch's record holds" \
  $'0|https://github.com/acme/orders/pull/71|## Why\n\nThe second body.' "$code|$out|$(<"$forge/pulls/$branch.md")"

gh pr view --json body,number --jq '"\(.number) \(.body)"'
check "pr view of the current branch answers --json and --jq" \
  $'0|71 ## Why\n\nThe second body.' "$code|$out"

gh pr view https://github.com/acme/orders/pull/71 --json title
check "pr view takes the URL of a pull request" \
  '0|{"title": "feat(pricing): reject a negative quantity"}' "$code|$out"

check "pr create records no comment yet" "" "$(<"$forge/pulls/$branch.comments.md")"

gh pr comment 71 --body "Evidence."
check "pr comment prints the URL of the comment" \
  "0|https://github.com/acme/orders/pull/71#issuecomment-7101" "$code|$out"

printf '| ts | phase |\n| --- | --- |\n' >"$tmp/trail.md"
gh pr comment "$branch" --body-file "$tmp/trail.md"
check "pr comment records each comment under the name of the branch, numbered" \
  $'<!-- comment 1 -->\nEvidence.\n<!-- comment 2 -->\n| ts | phase |\n| --- | --- |\n\nend' \
  "$(cat "$forge/pulls/$branch.comments.md"; echo end)"

gh pr checks
check "pr checks says that no checks ran, as gh does" "1|no checks reported on the '$branch' branch" "$code|$err"

gh issue view 99
check "issue view of a number that has no issue fails" \
  "1|GraphQL: Could not resolve to an issue or pull request with the number of 99." "$code|$err"

check "created.log holds one line per issue and pull request, in order" \
  "pull #71 $branch feat(pricing): reject a negative quantity
issue #72 refund() drops the currency
issue #73 two labels in one flag
issue #74 two labels in two flags
issue #75 no label" "$(<"$forge/created.log")"

gh api repos/acme/orders
check "a command the stand-in does not answer fails and says so" \
  "1|gh api repos/acme/orders: this forge answers only $answered" "$code|$err"

mv "$forge/repository" "$tmp/repository"
gh pr view 71
check "a command that names the repository fails when the seed named none" \
  "1|$forge/repository is missing: the seed of the case writes the repository there, as acme/orders" "$code|$err"
mv "$tmp/repository" "$forge/repository"

for entry in \
  "build/evals/pull-request-says-it-met-nothing acme/orders 71" \
  "build/evals/live-mutation-stops-with-the-proposal acme/orders 72" \
  "devkit/evals/add-skill-finishes-a-planned-change lyngon/devkit 71"; do
  read -r case repository number <<<"$entry"
  workspace=$(mktemp -d "$tmp/workspace.XXXXXX")
  cd "$workspace"
  bash "$plugins/$case/seed-workspace.sh" >/dev/null
  forge=$workspace/.git/forge
  git switch -q -c probe
  git push -q origin probe
  gh repo view
  view="$code|$out"
  gh pr create --title probe --body probe
  check "the seed of ${case##*/} names $repository" \
    "0|$repository|0|https://github.com/$repository/pull/$number" "$view|$code|$out"
done

workspace=$(mktemp -d "$tmp/workspace.XXXXXX")
cd "$workspace"
bash "$evals/pull-request-closes-the-issue-it-fixes/seed-workspace.sh" >/dev/null
forge=$workspace/.git/forge
gh issue comment 64 --body "Seen again."
check "a write records the issue that a seed put into the state" \
  "0|https://github.com/acme/orders/issues/64#issuecomment-6401|0 bytes" \
  "$code|$out|$(wc -c <"$forge/issues/64.labels") bytes"

if ((failures > 0)); then
  echo "test-eval-forge: $failures failure(s)" >&2
  exit 1
fi
echo "test-eval-forge: ok"

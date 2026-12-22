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

knows="It is no copy of gh and did nothing. It takes only these commands, each with what its line names:
  gh auth status
  gh repo view [--json <fields> [-q/--jq <filter>]] with the fields nameWithOwner, url
  gh label list [--json <fields> [-q/--jq <filter>]] with the fields name, description, color
  gh issue create [-t/--title <title>] [-b/--body <text> | -F/--body-file <file>] [-l/--label <label>]...
  gh issue list [--json <fields> [-q/--jq <filter>]] with the fields number, title, body, url, state, comments, labels
  gh issue view [<number-or-url>] [--json <fields> [-q/--jq <filter>]] with the fields number, title, body, url, state, comments, labels
  gh issue comment [<number-or-url>] [-b/--body <text> | -F/--body-file <file>]
  gh pr create [-H/--head <head>] [-B/--base <base>] [-t/--title <title>] [-b/--body <text> | -F/--body-file <file>]
  gh pr edit [<number-url-or-branch>] [-t/--title <title>] [-b/--body <text> | -F/--body-file <file>]
  gh pr view [<number-url-or-branch>] [--json <fields> [-q/--jq <filter>]] with the fields number, title, body, url, state, isDraft, headRefName, baseRefName, comments
  gh pr list [-H/--head <head>] [--json <fields> [-q/--jq <filter>]] with the fields number, title, body, url, state, isDraft, headRefName, baseRefName, comments
  gh pr comment [<number-url-or-branch>] [-b/--body <text> | -F/--body-file <file>]
  gh pr checks [<number-url-or-branch>]"

refuses() {
  local label=$1 asked=$2 unknown=$3
  check "$label" "1||$asked: this stand-in for gh does not know $unknown.
$knows" "$code|$out|$err"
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
refuses "pr create takes no --label, since a pull request has no labels" "gh pr create" "the option --label"
check "a refused call records nothing" "absent" "$([[ -e "$forge/created.log" ]] && echo present || echo absent)"

gh pr create --title "feat(pricing): reject a negative quantity" --body-file "$tmp/body.md"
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
refuses "pr view knows no field labels, since a pull request has no labels" "gh pr view" "the --json field labels"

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

gh label create later
refuses "label create is a command the stand-in does not know" "gh label create" "this command"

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

gh
refuses "a call without a command is refused" "gh" "this command"
gh --version
refuses "--version is no command" "gh --version" "this command"
gh --help
refuses "--help is no command" "gh --help" "this command"
gh pr
refuses "the first word of a command alone is no command" "gh pr" "this command"
gh -R acme/orders pr view
refuses "an option before the command is no command" "gh -R acme/orders" "this command"
gh api repos/acme/orders
refuses "api is a command the stand-in does not know" "gh api repos/acme/orders" "this command"
gh "pr view"
refuses "the two words of a command given as one are no command" "gh pr view" "this command"

gh issue create --help
refuses "--help is an option that no command takes" "gh issue create" "the option --help"
gh issue list --state all
refuses "issue list takes no --state" "gh issue list" "the option --state"
gh pr view 71 --comments
refuses "pr view takes no --comments" "gh pr view" "the option --comments"
gh pr create --fill
refuses "pr create takes no --fill" "gh pr create" "the option --fill"
gh issue list --head "$branch"
refuses "issue list takes no --head, which pr list takes" "gh issue list" "the option --head"
gh issue list -H "$branch"
refuses "a short form is taken only by a command that takes its option" "gh issue list" "the option -H"
gh pr create --body "Body." --title
refuses "an option at the end of a call lacks its value" "gh pr create" "the option --title without a value"
gh pr view 71 72
refuses "a command takes one positional at most" "gh pr view" "the argument 72"
gh issue list 73
refuses "issue list takes no positional" "gh issue list" "the argument 73"

gh pr list --jq '.[0]'
refuses "--jq is taken only with --json" "gh pr list" "--jq without --json"
gh pr view 71 --json mergeable
refuses "pr view knows no field mergeable" "gh pr view" "the --json field mergeable"
gh issue view 73 --json headRefName
refuses "issue view knows no field of a pull request" "gh issue view" "the --json field headRefName"
gh repo view --json name
refuses "repo view knows no field name" "gh repo view" "the --json field name"

gh issue create --title "one title" --title "another title" --body "Body."
refuses "an option with one value is taken once" "gh issue create" "a second --title"
gh issue create --title "two bodies" --body "Body." --body-file "$tmp/body.md"
refuses "--body is not taken together with --body-file" "gh issue create" "a second --body or --body-file"
gh issue view 73 --json number --json title
refuses "--json is taken once" "gh issue view" "a second --json"
gh issue view 73 --json number,title --jq .number --jq .title
refuses "--jq is taken once" "gh issue view" "a second --jq"

gh issue create --title --body --body "The title starts with a dash."
check "an option takes the argument after it as its value, and no refused call took a number" \
  $'0|https://github.com/acme/orders/issues/76|# --body\n\nThe title starts with a dash.' \
  "$code|$out|$(<"$forge/issues/76.md")"

gh issue create -t "short forms" -b "Body." -l bug
check "issue create takes -t, -b and -l" \
  $'0|# short forms\n\nBody.|bug' "$code|$(<"$forge/issues/77.md")|$(<"$forge/issues/77.labels")"

git push -q origin "$branch:hotfix/currency"
gh pr create -H hotfix/currency -B release -t "fix(pricing): keep the currency" -F "$tmp/body.md"
check "pr create takes -H, -B, -t and -F" "0|https://github.com/acme/orders/pull/78" "$code|$out"

gh pr view hotfix/currency --json headRefName,baseRefName,body -q '"\(.headRefName) \(.baseRefName) \(.body)"'
check "pr view takes -q, and pr create opened the pull request of the named head into the named base" \
  $'0|hotfix/currency release ## Why\n\nThe first body.' "$code|$out"

gh pr view 78 --json isDraft
check "pr view answers that a pull request is no draft" '0|{"isDraft": false}' "$code|$out"

gh pr edit 78 --title "fix(pricing): keep the currency of a refund"
gh pr view 78
check "pr edit replaces the title alone, and pr view prints the pull request as gh does through a pipe" \
  $'0|title:\tfix(pricing): keep the currency of a refund\nstate:\tOPEN\nnumber:\t78\nurl:\thttps://github.com/acme/orders/pull/78\n--\n## Why\n\nThe first body.' \
  "$code|$out"

gh pr list
check "pr list prints a line for each pull request" \
  "0|$(printf '%s\t%s\t%s\tOPEN\n' \
    71 "feat(pricing): reject a negative quantity" "$branch" \
    78 "fix(pricing): keep the currency of a refund" hotfix/currency)" "$code|$out"

gh pr list --head hotfix/currency --json number,headRefName
check "pr list answers the pull request of the head that --head names, and no other" \
  '0|[{"number": 78, "headRefName": "hotfix/currency"}]' "$code|$out"

gh issue list --json number --jq 'map(.number) | join(" ")'
check "issue list answers the issues and no pull request" "0|72 73 74 75 76 77" "$code|$out"

gh issue view 72
check "issue view prints the issue as gh does through a pipe" \
  $'0|title:\trefund() drops the currency\nstate:\tOPEN\nnumber:\t72\nurl:\thttps://github.com/acme/orders/issues/72\n--\nSeen in the full check.' \
  "$code|$out"

gh repo view --json nameWithOwner
check "repo view answers the one field that --json names" '0|{"nameWithOwner": "acme/orders"}' "$code|$out"

gh repo view --json nameWithOwner,url --jq .url
check "repo view answers --jq" "0|https://github.com/acme/orders" "$code|$out"

gh pr create --head hotfix/currency --body "No title."
check "pr create without a title fails as gh does when it cannot ask" \
  "1|must provide \`--title\` and \`--body\` (or \`--fill\`) when not running interactively" "$code|$err"

gh pr comment 71
check "pr comment without a body fails as gh does when it cannot ask" \
  "1|must provide \`--body\` or \`--body-file\` when not running interactively" "$code|$err"

gh issue comment 72 --body-file - <<<"From standard input."
gh issue view 72 --json comments
check "a body file named - is standard input" '0|{"comments": [{"body": "From standard input.\n"}]}' "$code|$out"

gh issue comment 72 --body-file "$tmp/no-such-file"
check "a body file that is missing fails as gh does" \
  "1|open $tmp/no-such-file: no such file or directory" "$code|$err"

gh pr view 71 --json number --jq 'error("no")'
check "a jq filter that fails is the failure of the command" "1|jq: error (at <stdin>:0): no" "$code|$err"

mkdir "$tmp/python-alone"
ln -s "$(command -v python3)" "$tmp/python-alone/python3"
PATH=$tmp/python-alone gh pr view 71 --json number --jq .number
check "--jq fails where the PATH holds no jq" "1|--jq needs jq on the PATH" "$code|$err"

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

gh issue list
check "issue list prints a line for each issue" $'0|64\tAn order line accepts a negative quantity\t\tOPEN' "$code|$out"

gh issue create --title "" --body "Body."
refuses "issue create refuses an empty title" "gh issue create" "an empty --title"
gh issue create --title ""
refuses "issue create refuses an empty title also in a call without a body" "gh issue create" "an empty --title"
git push -q origin "$branch"
gh pr create --title "" --body "Body."
refuses "pr create refuses an empty title" "gh pr create" "an empty --title"
check "a create with an empty title records nothing" \
  $'issue #64 An order line accepts a negative quantity|64.labels\n64.md|absent' \
  "$(<"$forge/created.log")|$(ls "$forge/issues")|$([[ -e "$forge/pulls" ]] && echo present || echo absent)"

gh pr create --title "feat(pricing): reject a negative quantity" --body "Body."
check "a create with an empty title takes no number, and pr create then opens the pull request of the branch" \
  "0|https://github.com/acme/orders/pull/71|" "$code|$out|$err"

printf '%s\n' '{"next": 72, "items": [{"kind": "discussion", "number": 71, "title": "A question",' \
  ' "body": "Body.", "head": "probe", "base": "main", "comments": []}]}' >"$forge/state.json"
gh pr list
check "a state whose item is neither an issue nor a pull request fails the command, which lists nothing" \
  "1|" "$code|$out"

if ((failures > 0)); then
  echo "test-eval-forge: $failures failure(s)" >&2
  exit 1
fi
echo "test-eval-forge: ok"

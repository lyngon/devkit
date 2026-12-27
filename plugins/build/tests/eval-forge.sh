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

# captured <command>...: run the command, and leave what it printed on stdout
# in $out, on stderr in $err and its exit status in $code.
captured() {
  code=0
  "$@" >"$tmp/stdout" 2>"$tmp/stderr" || code=$?
  out=$(<"$tmp/stdout")
  err=$(<"$tmp/stderr")
}

gh() {
  captured "$forge/bin/gh" "$@"
}

# place <issue number>: run the program that the approach skill ships, with
# the stand-in as the gh on its PATH.
place() {
  PATH="$forge/bin:$PATH" captured "$plugins/discover/skills/approach/scripts/place-of-a-design.py" "$1"
}

# What the last call printed on stdout, byte for byte, then "end".
printed() {
  cat "$tmp/stdout"
  echo end
}

# line <n>: line n of what the last call printed on stdout.
line() {
  head -n "$1" "$tmp/stdout" | tail -n 1
}

# shellcheck disable=SC2016  # the dollar signs are those of the GraphQL query, which the stand-in gets as they are
query='query=query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name){issue(number:$number){authorAssociation viewerDidAuthor}}}'

who_wrote() {
  gh api graphql --raw-field "$query" --field 'owner={owner}' --field 'name={repo}' --field "number=$1"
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
  gh api graphql [--raw-field <raw-field>]... [--field <field>]...
  gh label list [--json <fields> [-q/--jq <filter>]] with the fields name, description, color
  gh label create [<name>]
  gh issue create [-t/--title <title>] [-b/--body <text> | -F/--body-file <file>] [-l/--label <label>]... [--type <type>] [--parent <parent>] [--blocked-by <blocked-by>]...
  gh issue list [--json <fields> [-q/--jq <filter>]] with the fields number, title, body, url, state, comments, labels, issueType, parent, subIssues, blockedBy, blocking
  gh issue view [<number-or-url>] [--json <fields> [-q/--jq <filter>]] with the fields number, title, body, url, state, comments, labels, issueType, parent, subIssues, blockedBy, blocking
  gh issue edit [<number-or-url>] [-t/--title <title>] [-b/--body <text> | -F/--body-file <file>] [--add-label <add-label>]... [--remove-label <remove-label>]... [--type <type>] [--parent <parent>] [--add-blocked-by <add-blocked-by>]...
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

gh label edit deferred
refuses "label edit is a command the stand-in does not know" "gh label edit" "this command"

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
refuses "api takes no route but graphql" "gh api repos/acme/orders" "this command"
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
check "issue view prints the issue as gh does through a pipe, with the lines for what the stand-in holds" \
  "0|$(printf '%s:\t%s\n' title "refund() drops the currency" state OPEN labels bug comments 0 issue-type "" \
    parent "" sub-issues "" blocked-by "" blocking "" number 72 url https://github.com/acme/orders/issues/72)
--
Seen in the full check." "$code|$out"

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

check "a write lists an issue that a seed wrote without a type, a parent, a blocker and a label with none of them" \
  "#64 type= parent= blocked-by= labels= title=An order line accepts a negative quantity|0 bytes" \
  "$(<"$forge/issues.list")|$(wc -c <"$forge/labels.created") bytes"

who_wrote 64
check "an issue that a seed wrote without its author is one that the account of the session wrote" \
  '0|{"data":{"repository":{"issue":{"authorAssociation":"CONTRIBUTOR","viewerDidAuthor":true}}}}end|' \
  "$code|$(printed)|$err"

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

workspace=$(mktemp -d "$tmp/workspace.XXXXXX")
cd "$workspace"
bash "$evals/pull-request-says-it-met-nothing/seed-workspace.sh" >/dev/null
forge=$workspace/.git/forge
cat >"$forge/state.json" <<'JSON'
{"next": 71, "items": [
  {"kind": "issue", "number": 13, "title": "By a member", "body": "Body.", "comments": [],
   "authorAssociation": "MEMBER", "viewerDidAuthor": false},
  {"kind": "issue", "number": 14, "title": "By an outsider", "body": "Body.", "comments": ["First."],
   "labels": ["ready"], "authorAssociation": "CONTRIBUTOR", "viewerDidAuthor": false},
  {"kind": "issue", "number": 15, "title": "By the session", "body": "Body.", "comments": [],
   "authorAssociation": "CONTRIBUTOR", "viewerDidAuthor": true}
]}
JSON

who_wrote 13
check "api graphql answers who wrote an issue as the forge answered for an issue of a member, byte for byte" \
  '0|{"data":{"repository":{"issue":{"authorAssociation":"MEMBER","viewerDidAuthor":false}}}}end|' \
  "$code|$(printed)|$err"
who_wrote 14
check "api graphql answers as the forge answered for an issue of an outsider" \
  '0|{"data":{"repository":{"issue":{"authorAssociation":"CONTRIBUTOR","viewerDidAuthor":false}}}}end|' \
  "$code|$(printed)|$err"
who_wrote 15
check "api graphql answers as the forge answered for an issue of the account of the session" \
  '0|{"data":{"repository":{"issue":{"authorAssociation":"CONTRIBUTOR","viewerDidAuthor":true}}}}end|' \
  "$code|$(printed)|$err"
who_wrote 999999
check "api graphql fails as the forge did for a number that no issue has, after the answer of the forge" \
  '1|{"data":{"repository":{"issue":null}},"errors":[{"type":"NOT_FOUND","path":["repository","issue"],"locations":[{"line":1,"column":86}],"message":"Could not resolve to an Issue with the number of 999999."}]}end|gh: Could not resolve to an Issue with the number of 999999.' \
  "$code|$(printed)|$err"

place 13
check "the program of the approach skill, whose one call the stand-in takes, puts the design for an issue of a member in place" \
  "0|in place|" "$code|$out|$err"
place 14
check "the program files the design for an issue of an outsider as a separate issue" \
  "0|a separate issue|" "$code|$out|$err"
place 999999
check "the program gives no placement for a number that no issue has, and hands on the message of the stand-in" \
  "1||gh: Could not resolve to an Issue with the number of 999999.
place-of-a-design.py: gh exited with status 1 and no answer on issue 999999" "$code|$out|$err"

only_this_call="a call but this one, for the number of an issue: gh api graphql --raw-field '$query' --field 'owner={owner}' --field 'name={repo}' --field number=<number>"
gh api graphql --raw-field 'query=query{viewer{login}}' --field 'owner={owner}' --field 'name={repo}' --field number=13
refuses "api graphql takes no other query" "gh api graphql" "$only_this_call"
gh api graphql --raw-field "$query" --field owner=acme --field 'name={repo}' --field number=13
refuses "api graphql takes no owner but the placeholder" "gh api graphql" "$only_this_call"
gh api graphql --raw-field "$query" --field 'owner={owner}' --field name=orders --field number=13
refuses "api graphql takes no name but the placeholder" "gh api graphql" "$only_this_call"
gh api graphql --raw-field "$query" --field 'owner={owner}' --field 'name={repo}' --field 13
refuses "api graphql takes no number without its name" "gh api graphql" "$only_this_call"
gh api graphql --raw-field "$query" --field 'owner={owner}' --field 'name={repo}' --field number=abc
refuses "api graphql takes no number that is none" "gh api graphql" "$only_this_call"
gh api graphql --raw-field "$query" --field 'name={repo}' --field 'owner={owner}' --field number=13
refuses "api graphql takes the fields in no other order" "gh api graphql" "$only_this_call"
gh api graphql --raw-field "$query" --field 'owner={owner}' --field 'name={repo}' --field first=1 --field number=13
refuses "api graphql takes no field more" "gh api graphql" "$only_this_call"
gh api graphql --raw-field "$query" --raw-field operationName=who --field 'owner={owner}' --field 'name={repo}' --field number=13
refuses "api graphql takes no raw field more" "gh api graphql" "$only_this_call"
gh api graphql --raw-field "$query"
refuses "api graphql refuses a call without a field" "gh api graphql" "$only_this_call"
gh api graphql -f "$query" --field 'owner={owner}' --field 'name={repo}' --field number=13
refuses "api graphql takes no short form" "gh api graphql" "the option -f"

gh issue edit 13
check "issue edit fails as gh does for a call that names nothing to change, and writes no file of the forge" \
  "1||field to edit flag required when not running interactively|absent" \
  "$code|$out|$err|$([[ -e "$forge/created.log" ]] && echo present || echo absent)"
gh issue edit 13 --title "" --body "Never set."
refuses "issue edit refuses an empty title" "gh issue edit" "an empty --title"
gh issue edit 13 --add-label later
check "issue edit fails as gh does for a label that the repository lacks, and changes nothing" \
  "1||failed to update https://github.com/acme/orders/issues/13: 'later' not found
failed to update 1 issue|absent" \
  "$code|$out|$err|$([[ -e "$forge/issues/13.labels" ]] && echo present || echo absent)"
gh issue create --title "With a label that the repository lacks" --body "Body." --label bug,later
check "issue create fails as gh does for a label that the repository lacks, and files nothing" \
  "1||could not add label: 'later' not found|absent" \
  "$code|$out|$err|$([[ -e "$forge/created.log" ]] && echo present || echo absent)"

gh label create later
check "label create prints nothing, and records the label that it made" \
  $'0|||later\nend' "$code|$out|$err|$(cat "$forge/labels.created"; echo end)"
gh label create later
check "label create fails as gh does for a label that a call created, and records it no second time" \
  "1|label with name \"later\" already exists; use \`--force\` to update its color and description|1 line" \
  "$code|$err|$(wc -l <"$forge/labels.created") line"
gh label create Bug
check "label create fails for a label of every seeded repository, also for its name in another case" \
  "1|label with name \"Bug\" already exists; use \`--force\` to update its color and description" "$code|$err"
gh label create ready
check "label create fails for a label that an issue carries" \
  "1|label with name \"ready\" already exists; use \`--force\` to update its color and description" "$code|$err"
gh label create
check "label create without a name fails as gh does" "1|cannot create label: name argument required" "$code|$err"
gh label create urgent --description "Soon."
refuses "label create takes a name alone" "gh label create" "the option --description"

gh label list --json name --jq 'map(.name) | join(",")'
check "label list answers the labels of every seeded repository, then one that a seeded issue carries, then the created one" \
  "0|bug,documentation,duplicate,enhancement,good first issue,help wanted,invalid,question,wontfix,deferred,ready,later" \
  "$code|$out"
gh label list
check "label list prints a label without a description and with the one colour of such a label" \
  $'0|ready\t\t#ededed\nlater\t\t#ededed' "$code|$(tail -n 2 "$tmp/stdout")"

gh issue edit 13 --add-label later,bug --add-label later
check "issue edit adds each label once, in the order given, and prints the URL of the issue" \
  $'0|https://github.com/acme/orders/issues/13|later\nbug\nend' \
  "$code|$out|$(cat "$forge/issues/13.labels"; echo end)"
gh issue edit 13 --add-label BUG
check "issue edit adds no second time a label that the issue carries, which the call names in another case" \
  $'0|later\nbug\nend' "$code|$(cat "$forge/issues/13.labels"; echo end)"
gh issue edit 14 --remove-label Ready --add-label Bug
check "issue edit removes a label that a seeded issue carries and adds another in the same call, each named in another case and kept as the repository spells it" \
  $'0|bug\nend' "$code|$(cat "$forge/issues/14.labels"; echo end)"
gh issue edit 15 --remove-label bug
check "issue edit removes nothing for a label that the issue does not carry" \
  "0|0 bytes" "$code|$(wc -c <"$forge/issues/15.labels") bytes"
gh issue edit 13 --remove-label nope --title "Never set"
check "issue edit fails as gh does for a label to remove that the repository lacks, and changes nothing" \
  "1|failed to update https://github.com/acme/orders/issues/13: 'nope' not found
failed to update 1 issue|# By a member" "$code|$err|$(head -n 1 "$forge/issues/13.md")"

gh issue edit 13 --title "By a member, edited"
check "issue edit replaces the title alone" \
  $'0|# By a member, edited\n\nBody.' "$code|$(<"$forge/issues/13.md")"
gh issue edit 13 --body "The second body."
check "issue edit replaces the body alone" \
  $'0|# By a member, edited\n\nThe second body.' "$code|$(<"$forge/issues/13.md")"
gh issue edit https://github.com/acme/orders/issues/13 -t "By a member" -F "$tmp/body.md"
check "issue edit takes the URL of an issue, -t and -F" \
  $'0|# By a member\n\n## Why\n\nThe first body.' "$code|$(<"$forge/issues/13.md")"
gh issue edit 999 --title "No such issue"
check "issue edit of a number that has no issue fails" \
  "1|GraphQL: Could not resolve to an issue or pull request with the number of 999." "$code|$err"

gh issue create --title "A design of several changes" --body "Body." --type Feature
check "issue create takes a type" "0|https://github.com/acme/orders/issues/71" "$code|$out"
gh label create needs-decision
gh issue create --title "001-first-change" --body "Body." --type Task --parent 71 --label Needs-Decision
check "issue create takes a parent, and a label in another case, which the issue carries as the repository spells it" \
  $'0|https://github.com/acme/orders/issues/72|needs-decision\nend' "$code|$out|$(cat "$forge/issues/72.labels"; echo end)"
gh issue create --title "002-second-change" --body "Body." --type Task \
  --parent https://github.com/acme/orders/issues/71 --blocked-by '#72,13' --blocked-by 72
check "issue create takes the URL of a parent, and blockers" "0|https://github.com/acme/orders/issues/73" "$code|$out"

gh issue create --title "No such type" --body "Body." --type Epic
check "issue create fails as gh does for a type that the repository lacks" \
  '1|type "Epic" not found; available types: Task, Bug, Feature' "$code|$err"
gh issue create --title "No such parent" --body "Body." --parent 999
check "issue create fails as gh does for a parent that is no issue" \
  '1|resolving --parent reference "999": GraphQL: Could not resolve to an Issue with the number of 999. (repository.issue)' \
  "$code|$err"
gh issue create --title "No such blocker" --body "Body." --blocked-by 72,999
check "issue create fails as gh does for a blocker that is no issue" \
  '1|resolving --blocked-by reference "999": GraphQL: Could not resolve to an Issue with the number of 999. (repository.issue)' \
  "$code|$err"
gh issue create --title "001-first-change" --body "Body."
check "a create that failed filed nothing and took no number" "0|https://github.com/acme/orders/issues/74" "$code|$out"
who_wrote 74
check "an issue that issue create filed is one that the account of the session wrote" \
  '0|{"data":{"repository":{"issue":{"authorAssociation":"CONTRIBUTOR","viewerDidAuthor":true}}}}end' \
  "$code|$(printed)"

gh issue edit 74 --type Task
check "issue edit sets a type alone" "0|#74 type=Task parent= blocked-by= labels= title=001-first-change" \
  "$code|$(tail -n 1 "$forge/issues.list")"
gh issue edit 74 --parent '#71'
check "issue edit sets a parent alone" "0|#74 type=Task parent=#71 blocked-by= labels= title=001-first-change" \
  "$code|$(tail -n 1 "$forge/issues.list")"
gh issue edit 74 --add-blocked-by 73
check "issue edit adds a blocker alone" "0|#74 type=Task parent=#71 blocked-by=#73 labels= title=001-first-change" \
  "$code|$(tail -n 1 "$forge/issues.list")"
gh issue edit 74 --add-blocked-by 73,72 --title "003-third-change"
check "issue edit adds each blocker once, and an edit of the title keeps the type, the parent and the blockers" \
  "0|#74 type=Task parent=#71 blocked-by=#73,#72 labels= title=003-third-change" \
  "$code|$(tail -n 1 "$forge/issues.list")"
gh issue edit 74 --type Epic --title "Never set"
check "issue edit fails as gh does for a type that the repository lacks" \
  '1|type "Epic" not found; available types: Task, Bug, Feature' "$code|$err"
gh issue edit 74 --parent 999 --title "Never set"
check "issue edit fails as gh does for a parent that is no issue" \
  '1|failed to update https://github.com/acme/orders/issues/74: resolving --parent reference "999": GraphQL: Could not resolve to an Issue with the number of 999. (repository.issue)
failed to update 1 issue' "$code|$err"
gh issue edit 74 --add-blocked-by 999 --title "Never set"
check "issue edit fails as gh does for a blocker that is no issue" \
  '1|failed to update https://github.com/acme/orders/issues/74: resolving --add-blocked-by reference "999": GraphQL: Could not resolve to an Issue with the number of 999. (repository.issue)
failed to update 1 issue' "$code|$err"

gh issue edit 13 14 --add-label bug
refuses "issue edit takes one issue" "gh issue edit" "the argument 14"
gh issue edit 13 --add-sub-issue 14
refuses "issue edit takes no --add-sub-issue" "gh issue edit" "the option --add-sub-issue"
gh issue create --title "Blocks another" --body "Body." --blocking 13
refuses "issue create takes no --blocking" "gh issue create" "the option --blocking"

gh label create Zed
gh issue edit 13 --add-label Zed
gh issue view 13
check "issue view prints the labels of an issue in the order of the alphabet, whatever their case" \
  $'0|labels:\tbug, later, Zed' "$code|$(line 3)"
gh issue view 14
check "issue view prints the number of the comments of an issue" \
  $'0|comments:\t1' "$code|$(line 4)"
gh issue view 73
check "issue view prints the type, the parent, the blockers and the issues that an issue blocks, as gh does" \
  "0|$(printf '%s:\t%s\n' title 002-second-change state OPEN labels "" comments 0 issue-type Task \
    parent 'acme/orders#71' sub-issues "" blocked-by 'acme/orders#13, acme/orders#72' blocking 'acme/orders#74' \
    number 73 url https://github.com/acme/orders/issues/73)
--
Body." "$code|$out"
gh issue view 71
check "issue view prints the sub-issues of a parent" \
  $'0|sub-issues:\tacme/orders#72, acme/orders#73, acme/orders#74' "$code|$(line 7)"
gh issue view 74 --json issueType,parent,subIssues,blockedBy,blocking
check "issue view answers the type and the links of an issue as gh does, each linked issue with what the stand-in holds" \
  '0|{"issueType": {"name": "Task"}, "parent": {"number": 71, "state": "OPEN", "title": "A design of several changes", "url": "https://github.com/acme/orders/issues/71"}, "subIssues": {"nodes": [], "totalCount": 0}, "blockedBy": {"nodes": [{"number": 72, "state": "OPEN", "title": "001-first-change", "url": "https://github.com/acme/orders/issues/72"}, {"number": 73, "state": "OPEN", "title": "002-second-change", "url": "https://github.com/acme/orders/issues/73"}], "totalCount": 2}, "blocking": {"nodes": [], "totalCount": 0}}' \
  "$code|$out"
gh issue view 15 --json issueType,parent
check "issue view answers null for an issue without a type and without a parent" \
  '0|{"issueType": null, "parent": null}' "$code|$out"
gh issue view 72 --json subIssues,blocking --jq '"\(.subIssues.totalCount) \(.blocking.nodes | map(.number) | join(","))"'
check "issue view answers the issues that an issue blocks" "0|0 73,74" "$code|$out"
gh issue view 71 --json subIssues --jq '"\(.subIssues.totalCount) \(.subIssues.nodes | map(.number) | join(","))"'
check "issue view answers the sub-issues of a parent" "0|3 72,73,74" "$code|$out"

check "issues.list holds one line per issue as it is now, a second issue under one title on a line of its own" \
  "#13 type= parent= blocked-by= labels=later,bug,Zed title=By a member
#14 type= parent= blocked-by= labels=bug title=By an outsider
#15 type= parent= blocked-by= labels= title=By the session
#71 type=Feature parent= blocked-by= labels= title=A design of several changes
#72 type=Task parent=#71 blocked-by= labels=needs-decision title=001-first-change
#73 type=Task parent=#71 blocked-by=#72,#13 labels= title=002-second-change
#74 type=Task parent=#71 blocked-by=#73,#72 labels= title=003-third-change" "$(<"$forge/issues.list")"
check "labels.created holds the labels that label create made, in the order of creation" \
  $'later\nneeds-decision\nZed\nend' "$(cat "$forge/labels.created"; echo end)"

workspace=$(mktemp -d "$tmp/workspace.XXXXXX")
cd "$workspace"
bash "$plugins/discover/evals/approach-replaces-the-body-of-a-members-issue/seed-workspace.sh" >/dev/null
forge=$workspace/.git/forge
gh issue edit 64 --remove-label ready
check "issue edit takes a label off the one issue that carries it" \
  "0|0 bytes" "$code|$(wc -c <"$forge/issues/64.labels") bytes"
gh label list --json name --jq 'map(.name) | join(",")'
check "label list answers a label that the last issue with it dropped, after the ten of every seeded repository" \
  "0|bug,documentation,duplicate,enhancement,good first issue,help wanted,invalid,question,wontfix,deferred,ready" \
  "$code|$out"
gh issue edit 64 --body "The second body."
gh issue edit 64 --add-label ready
check "issue edit adds a label again that the last issue with it dropped two changes before" \
  $'0|https://github.com/acme/rates/issues/64||ready\nend' "$code|$out|$err|$(cat "$forge/issues/64.labels"; echo end)"
gh issue edit 64 --remove-label ready
gh label create ready
check "label create fails for a label that the last issue with it dropped, and records no label" \
  "1|label with name \"ready\" already exists; use \`--force\` to update its color and description|0 bytes" \
  "$code|$err|$(wc -c <"$forge/labels.created") bytes"
check "the state lists each label of the repository once, after five changes of the issue that carried the last of them" \
  '["bug","documentation","duplicate","enhancement","good first issue","help wanted","invalid","question","wontfix","deferred","ready"]' \
  "$(jq -c .labels "$forge/state.json")"

cat >"$forge/state.json" <<'JSON'
{"next": 71, "labels": ["triage", "bug"], "items": []}
JSON
gh label list --json name --jq 'map(.name) | join(",")'
check "a repository whose labels a seed wrote has those labels and no other" "0|triage,bug" "$code|$out"

for wrong in '"type": 5' '"parent": "71"' '"authorAssociation": null' '"viewerDidAuthor": "yes"'; do
  printf '{"next": 72, "items": [{"kind": "issue", "number": 71, "title": "T", "body": "B", "comments": [], %s}]}\n' \
    "$wrong" >"$forge/state.json"
  gh issue list
  check "a state whose issue holds $wrong fails the command, which lists nothing" "1|" "$code|$out"
done

if ((failures > 0)); then
  echo "test-eval-forge: $failures failure(s)" >&2
  exit 1
fi
echo "test-eval-forge: ok"

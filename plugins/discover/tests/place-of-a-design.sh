#!/usr/bin/env bash
# shellcheck disable=SC2016  # the query holds a literal $ for the forge
# Exercise the approach skill's place-of-a-design.py the way the skill calls it,
# by its path: the placement for each of the five clauses of its rule, the one
# call that it sends to the forge, what it does when the forge gives no answer,
# and the arguments that it refuses. Every run of the program gets an empty
# environment whose PATH is this file's one argument, the directories of the
# tools in the baseline's lyngon.scriptTools, and after them the directory of a
# gh of this test, since no script tool is a gh. That gh keeps the arguments it
# got and prints what the real forge printed, from the files under
# forge-answers/. Run through `devenv test`.
set -euo pipefail

if (($# != 1)); then
  echo "usage: place-of-a-design.sh <the PATH that holds the script tools>" >&2
  exit 2
fi
script_tools=$1
tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script=$tests/../skills/approach/scripts/place-of-a-design.py
recorded=$tests/forge-answers
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

forge=$tmp/forge
mkdir "$forge"
cat >"$forge/gh" <<EOF
#!/bin/sh
printf '%s\n' "\$@" >>"$forge/received"
cat "$forge/standard-output"
cat "$forge/standard-error" >&2
read -r status <"$forge/exit-status"
exit "\$status"
EOF
chmod +x "$forge/gh"

# the_forge_gives <exit status> <file of its standard output> <file of its
# standard error>: what the gh of this test does at its next call.
the_forge_gives() {
  echo "$1" >"$forge/exit-status"
  cp "$2" "$forge/standard-output"
  cp "$3" "$forge/standard-error"
}

# place <argument...>: run the program, and keep its two outputs, its exit
# status and the arguments that the gh of this test got, one on a line.
place() {
  rm -f "$forge/received"
  status=0
  printed=$(env -i PATH="$script_tools:$forge" "$script" "$@" 2>"$tmp/said") || status=$?
  said=$(<"$tmp/said")
  received=
  if [[ -e "$forge/received" ]]; then
    received=$(<"$forge/received")
  fi
}

pass() {
  echo "ok: $1"
}

fail() {
  echo "FAIL: $1: $2"
  failures=$((failures + 1))
}

# expect <label> <exit status> <standard output> <standard error>: the last
# run exited with the status and printed exactly those two.
expect() {
  local label=$1 wanted_status=$2 wanted_printed=$3 wanted_said=$4
  if ((status == wanted_status)) && [[ "$printed" == "$wanted_printed" && "$said" == "$wanted_said" ]]; then
    pass "$label"
  else
    fail "$label" "expected exit $wanted_status, '$wanted_printed' on standard output and '$wanted_said' on standard error, got exit $status, '$printed' and '$said'"
  fi
}

# The devkit has no issue by an OWNER or a COLLABORATOR, so those two answers
# are the one recorded for issue 13, by a MEMBER, with the association replaced.
by_a_member=$(<"$recorded/issue-13.json")
printf '%s\n' "${by_a_member/MEMBER/OWNER}" >"$tmp/by-an-owner.json"
printf '%s\n' "${by_a_member/MEMBER/COLLABORATOR}" >"$tmp/by-a-collaborator.json"

the_forge_gives 0 "$tmp/by-an-owner.json" /dev/null
place 13
expect "the design for an issue by an OWNER goes in place" 0 "in place" ""

the_forge_gives 0 "$recorded/issue-13.json" /dev/null
place 13
expect "the design for an issue by a MEMBER goes in place" 0 "in place" ""

the_forge_gives 0 "$tmp/by-a-collaborator.json" /dev/null
place 13
expect "the design for an issue by a COLLABORATOR goes in place" 0 "in place" ""

the_forge_gives 0 "$recorded/issue-246.json" /dev/null
place 246
expect "the design for an issue that the session's account wrote goes in place, also where its author is a CONTRIBUTOR" 0 "in place" ""

the_forge_gives 0 "$recorded/outsider-cli-cli-14970.json" /dev/null
place 14970
expect "the design for every other issue is a separate issue, also where its author is a CONTRIBUTOR" 0 "a separate issue" ""

the_forge_gives 0 "$recorded/issue-13.json" /dev/null
place 13
sent='api
graphql
--raw-field
query=query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name){issue(number:$number){authorAssociation viewerDidAuthor}}}
--field
owner={owner}
--field
name={repo}
--field
number=13'
if [[ "$received" == "$sent" ]]; then
  pass "the program asks the forge once, with the one query for the two fields of the issue"
else
  fail "the program asks the forge once, with the one query for the two fields of the issue" "the gh of this test got these arguments, one on a line:"$'\n'"$received"
fi

the_forge_gives 1 "$recorded/issue-999999.json" "$recorded/issue-999999.stderr"
place 999999
expect "a forge that fails gets no placement, and its message is handed on" 1 "" \
  'gh: Could not resolve to an Issue with the number of 999999.
place-of-a-design.py: gh exited with status 1 and no answer on issue 999999'

the_forge_gives 0 "$recorded/issue-999999.json" /dev/null
place 999999
expect "an answer that holds no issue gets no placement, and the answer is handed on" 1 "" \
  "place-of-a-design.py: the answer of the forge holds no issue 999999: $(<"$recorded/issue-999999.json")"

usage="usage: place-of-a-design.py <issue number>"
the_forge_gives 0 "$recorded/issue-13.json" /dev/null

place
expect "no argument is refused with the usage" 2 "" "$usage"

place 13 246
expect "a second argument is refused with the usage" 2 "" "$usage"

place 0
expect "the number 0 is refused with the usage" 2 "" "$usage"

place 13x
expect "a number with a letter after it is refused with the usage" 2 "" "$usage"

place "#13"
expect "a number with a hash before it is refused with the usage" 2 "" "$usage"

if ((failures > 0)); then
  echo "test-place-of-a-design: $failures failure(s)" >&2
  exit 1
fi
echo "test-place-of-a-design: ok"

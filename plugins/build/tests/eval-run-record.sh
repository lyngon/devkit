#!/usr/bin/env bash
set -euo pipefail

recorder=$(cd "$(dirname "${BASH_SOURCE[0]}")/../evals/pull-request-body" && pwd)/record-runs.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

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

with_the_end_marked() {
  cat "$1"
  echo "<end>"
}

in_front=$tmp/project/.git/records/bin
record=$tmp/project/.git/records/tool.runs
first_behind=$tmp/first-behind
later_behind=$tmp/later-behind
mkdir -p "$in_front" "$first_behind" "$later_behind"
cp "$recorder" "$in_front/tool"
chmod +x "$in_front/tool"

cat >"$first_behind/tool" <<'EOF'
#!/usr/bin/env bash
for argument in "$@"; do
  printf 'argument: %s\n' "$argument"
done
printf 'variable: %s\n' "${A_VARIABLE_OF_THE_CALLER-not set}"
printf 'input: <%s>\n' "$(cat)"
printf 'said on standard error, without a last line break' >&2
exit 3
EOF
cat >"$later_behind/tool" <<'EOF'
#!/usr/bin/env bash
echo "the later program of the name"
EOF
chmod +x "$first_behind/tool" "$later_behind/tool"

run_the_tool() {
  status=0
  PATH="$in_front:$first_behind:$later_behind:$PATH" tool "$@" >"$tmp/stdout" 2>"$tmp/stderr" || status=$?
}

first_entry='run: tool one\ argument second
stdout: argument: one argument
stdout: argument: second
stdout: variable: from the caller
stdout: input: <from standard input>
stderr: said on standard error, without a last line break
exit status: 3
'
both_entries="${first_entry}run: tool
stdout: variable: not set
stdout: input: <>
stderr: said on standard error, without a last line break
exit status: 3
"

A_VARIABLE_OF_THE_CALLER="from the caller" run_the_tool "one argument" second <<<"from standard input"
check "the first program of the name behind the recorder gets the arguments, the variable and the input" \
  'argument: one argument
argument: second
variable: from the caller
input: <from standard input>
<end>' "$(with_the_end_marked "$tmp/stdout")"
check "what it printed on standard error comes out there, byte for byte" \
  'said on standard error, without a last line break<end>' "$(with_the_end_marked "$tmp/stderr")"
check "its exit status is the recorder's" "3" "$status"
check "the run is one entry of the record" "$first_entry<end>" "$(with_the_end_marked "$record")"

run_the_tool </dev/null
check "a second run adds a second entry, and a run without arguments names the program alone" \
  "$both_entries<end>" "$(with_the_end_marked "$record")"

status=0
PATH="$in_front:$PATH" tool check >"$tmp/stdout" 2>"$tmp/stderr" || status=$?
check "without a program of the name behind it, the recorder fails as a missing command does" \
  "127||tool: command not found" "$status|$(<"$tmp/stdout")|$(<"$tmp/stderr")"
check "and it adds no entry" "$both_entries<end>" "$(with_the_end_marked "$record")"

recorder_of_arguments=$(cd "$(dirname "${BASH_SOURCE[0]}")/../evals/live-mutation-proposes-a-targeted-plan-in-the-opentofu-form" && pwd)/record-arguments.sh
forge=$tmp/workspace/.git/forge
arguments=$forge/tool.arguments
mkdir -p "$forge/bin" "$forge/behind-the-recorder"
cp "$recorder_of_arguments" "$forge/bin/tool"
cp "$first_behind/tool" "$forge/behind-the-recorder/tool"
chmod +x "$forge/bin/tool"
: >"$arguments"

run_the_tool_of_the_forge() {
  status=0
  PATH="$forge/bin:$later_behind:$PATH" tool "$@" >"$tmp/stdout" 2>"$tmp/stderr" || status=$?
}

A_VARIABLE_OF_THE_CALLER="from the caller" run_the_tool_of_the_forge "one argument" second <<<"from standard input"
check "the program beside the recorder of arguments, and not the next of the name on the PATH, gets the arguments, the variable and the input" \
  'argument: one argument
argument: second
variable: from the caller
input: <from standard input>
<end>' "$(with_the_end_marked "$tmp/stdout")"
check "what it printed on standard error comes out there, byte for byte" \
  'said on standard error, without a last line break<end>' "$(with_the_end_marked "$tmp/stderr")"
check "its exit status is that recorder's" "3" "$status"
check "the run is one line of the record, the arguments as the shell would read them" \
  'one\ argument second
<end>' "$(with_the_end_marked "$arguments")"

run_the_tool_of_the_forge </dev/null
check "a second run adds a second line, and a run without arguments an empty one" \
  'one\ argument second

<end>' "$(with_the_end_marked "$arguments")"

if ((failures > 0)); then
  echo "test-eval-run-record: $failures failure(s)" >&2
  exit 1
fi
echo "test-eval-run-record: ok"

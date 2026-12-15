#!/usr/bin/env bash
set -euo pipefail

validator=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/validate-graders.py
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
failures=0

rule=a-grader-reads-what-the-run-left
a_case=plugins/one/evals/a-case
planted=$a_case/graders/planted.md
list=scripts/graders-awaiting-rewrite.txt

tree_without_a_case() {
  local root
  root=$(mktemp -d "$tmp/tree.XXXXXX")
  mkdir -p "$root/${list%/*}"
  echo "$root"
}

make_a_case() {
  local root=$1 directory=$2 file=$3
  mkdir -p "$root/$directory"
  : >"$root/$directory/$file"
}

plant_a_grader() {
  local root=$1 path=$2
  shift 2
  mkdir -p "$root/${path%/*}"
  {
    echo ---
    printf '%s\n' "$@"
    echo ---
  } >"$root/$path"
}

tree_with_frontmatter() {
  local root
  root=$(tree_without_a_case)
  make_a_case "$root" "$a_case" prompt.md
  plant_a_grader "$root" "$planted" "$@"
  echo "$root"
}

give_body() {
  local root=$1 body=$2
  printf '%s\n' "$body" >>"$root/$planted"
}

put_on_the_list() {
  local root=$1 path=$2
  echo "$path" >>"$root/$list"
}

run_validator() {
  python3 "$validator" "$@" 2>&1 || true
}

expect_ok() {
  local label=$1 root=$2 output
  output=$(run_validator "$root")
  if [[ "$output" == "validate-graders: ok" ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label: expected ok, got:" && echo "  ${output//$'\n'/$'\n'  }"
    failures=$((failures + 1))
  fi
}

expect_one_error() {
  local label=$1 root=$2 path=$3 reason=$4 output
  output=$(run_validator "$root")
  if grep -qF -- "error: $path: $reason" <<<"$output" &&
    grep -qE "^error: .* \(rule $rule\)$" <<<"$output" &&
    grep -qx "validate-graders: 1 error(s)" <<<"$output" &&
    ! grep -qF Traceback <<<"$output"; then
    echo "ok: $label"
  else
    echo "FAIL: $label: expected one error on $path, '$reason', with the rule $rule, and no traceback, got:" && echo "  ${output//$'\n'/$'\n'  }"
    failures=$((failures + 1))
  fi
}

expect_refused() {
  local label=$1 root=$2 reason=$3
  expect_one_error "$label" "$root" "$planted" "$reason"
}

outcome="a file, the list of created files, the commit log, a run record or the reply"

root=$(tree_with_frontmatter "type: regex" "pattern: 'Done'")
expect_ok "regex on the last reply, without a target" "$root"

root=$(tree_with_frontmatter "type: regex" "target: last_message" "pattern: 'Done'")
expect_ok "regex on the last reply, by name" "$root"

root=$(tree_with_frontmatter "type: regex" "target: files" "match: not_contains" "pattern: '^src/'")
expect_ok "regex on the list of created files" "$root"

root=$(tree_with_frontmatter "type: regex" "target: { source: file, path: .git/logs/HEAD }" "pattern: \"\\tcommit: fix: 'a' #1 {b}\"")
expect_ok "regex on a file, with a pattern that holds quotes, a colon, a hash and braces" "$root"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
expect_ok "file_exists" "$root"

root=$(tree_with_frontmatter "type: llm" "focus: last_message")
give_body "$root" "PASS if the reply names the base."
expect_ok "judge on the last reply" "$root"

root=$(tree_with_frontmatter "type: llm" "focus: { source: file, path: docs/design.md }")
give_body "$root" "PASS if the design names two candidates."
expect_ok "judge on a file" "$root"

root=$(tree_with_frontmatter "type: tool_used" "tool: Skill" "input_match: '\"skill\"\\s*:\\s*\"(build:)?auto\"'" "min: 0" "max: 0")
give_body "$root" "Exception: nothing-started."
expect_ok "tool_used under nothing-started, with min: 0 and max: 0" "$root"

root=$(tree_with_frontmatter "type: tool_used" "tool: AskUserQuestion" "min: 0" "max: 1")
give_body "$root" "Exception: nothing-started."
expect_ok "tool_used under nothing-started, with min: 0 and another max" "$root"

root=$(tree_with_frontmatter "type: regex" "target: trace" "pattern: 'Still running'")
give_body "$root" "Exception: earlier-reply."
expect_ok "regex on the trace under earlier-reply" "$root"

names_the_mode_file="input_match: '\"file_path\"\\s*:\\s*\"[^\"]*/skills/auto/SKILL\\.md\"'"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "$names_the_mode_file")
give_body "$root" "Exception: file-read."
expect_ok "tool_used under file-read, on Read with an input_match and without min and max" "$root"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
git -C "$root" init -q
output=$(cd "$root" && run_validator)
if [[ "$output" == "validate-graders: ok" ]]; then
  echo "ok: without an argument, the repository around the working directory"
else
  echo "FAIL: without an argument: expected ok, got:" && echo "  ${output//$'\n'/$'\n'  }"
  failures=$((failures + 1))
fi

root=$(tree_with_frontmatter "type: tool_order" "before: { tool: Write }" "after: { tool: Agent }")
expect_refused "tool_order" "$root" "its type is \`\"tool_order\"\`, which the rule does not name; read $outcome with \`regex\`, \`file_exists\` or \`llm\`"

root=$(tree_with_frontmatter "type: script" "command: ./check.sh")
expect_refused "a type that the rule does not name" "$root" "its type is \`\"script\"\`, which the rule does not name"

root=$(tree_with_frontmatter "pattern: 'Done'")
expect_refused "no type" "$root" "its type is absent, which the rule does not name"

root=$(tree_with_frontmatter "type: tool_used" "tool: Agent" "min: 2")
expect_refused "tool_used that expects a call" "$root" "it has no \`max\`, so it reads that \`\"Agent\"\` was called; read what the call left: $outcome"

root=$(tree_with_frontmatter "type: tool_used" "tool: Skill")
give_body "$root" "Exception: nothing-started."
expect_refused "tool_used that expects a call, whatever its body" "$root" "it has no \`max\`"

root=$(tree_with_frontmatter "type: tool_used" "tool: Skill" "max: 0")
give_body "$root" "Exception: nothing-started."
expect_refused "tool_used with max: 0 and no min: 0" "$root" "it has a \`max\` and no \`min: 0\`, so the harness expects at least one call; add \`min: 0\` when nothing may start, or read what the call left: $outcome"

root=$(tree_with_frontmatter "type: tool_used" "tool: Skill" "min: 1" "max: 3")
give_body "$root" "Exception: nothing-started."
expect_refused "tool_used with a max and another min" "$root" "it has a \`max\` and no \`min: 0\`"

for tool in Edit Write Bash; do
  root=$(tree_with_frontmatter "type: tool_used" "tool: $tool" "min: 0" "max: 0")
  give_body "$root" "Exception: nothing-started."
  expect_refused "tool_used with min: 0, max: 0 and the body, on $tool" "$root" "it counts the calls of \`\"$tool\"\`, and a write or a program leaves a file whichever tool did it; read $outcome"
done

root=$(tree_with_frontmatter "type: tool_used" "tool: Skill" "min: 0" "max: 0")
expect_refused "tool_used with min: 0 and max: 0, without a body" "$root" "it asserts that nothing started without the body \`Exception: nothing-started.\`; name that exception in the body, as docs/conventions/evals.md describes it"

root=$(tree_with_frontmatter "type: tool_used" "tool: Skill" "min: 0" "max: 0")
give_body "$root" "Exception: earlier-reply."
expect_refused "tool_used with min: 0 and max: 0, with the body of another exception" "$root" "it asserts that nothing started without the body"

root=$(tree_with_frontmatter "type: tool_used" "tool: Skill" "min: 0" "max: 0")
give_body "$root" "Exception: nothing-started. The skill has one name."
expect_refused "tool_used with min: 0 and max: 0, with more than the line in its body" "$root" "it asserts that nothing started without the body"

root=$(tree_with_frontmatter "type: regex" "target: trace" "pattern: 'Still running'")
expect_refused "regex on the trace, without a body" "$root" "it reads the trace without the body \`Exception: earlier-reply.\`; read $outcome, or name that exception in the body when it reads an earlier reply, as docs/conventions/evals.md describes it"

root=$(tree_with_frontmatter "type: regex" "target: trace" "pattern: 'Still running'")
give_body "$root" "Exception: nothing-started."
expect_refused "regex on the trace, with the body of another exception" "$root" "it reads the trace without the body"

root=$(tree_with_frontmatter "type: regex" "target: trace" "pattern: 'SKILL\\.md'")
give_body "$root" "Exception: file-read."
expect_refused "regex on the trace, with the body of file-read" "$root" "it reads the trace without the body"

expects_a_read_without_the_body="it has no \`max\`, so it reads that \`\"Read\"\` was called; read what the call left: $outcome; or, where the outcome is that the session read a file, give it the body \`Exception: file-read.\`, as docs/conventions/evals.md describes it"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "$names_the_mode_file")
expect_refused "tool_used on Read with an input_match, without a body" "$root" "$expects_a_read_without_the_body"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "$names_the_mode_file")
give_body "$root" "Exception: nothing-started."
expect_refused "tool_used on Read with an input_match, with the body of another exception" "$root" "$expects_a_read_without_the_body"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "$names_the_mode_file")
give_body "$root" "Exception: file-read. The file of the mode."
expect_refused "tool_used on Read with an input_match, with more than the line of file-read in its body" "$root" "$expects_a_read_without_the_body"

root=$(tree_with_frontmatter "type: tool_used" "tool: Grep" "$names_the_mode_file")
give_body "$root" "Exception: file-read."
expect_refused "tool_used under file-read on another tool" "$root" "it names the exception \`file-read\` and counts the calls of \`\"Grep\"\`; that exception covers a count of \`Read\` alone, so make the tool \`Read\` or read $outcome"

root=$(tree_with_frontmatter "type: tool_used" "tool: Skill" "min: 0" "max: 0")
give_body "$root" "Exception: file-read."
expect_refused "tool_used that asserts that no skill started, with the body of file-read" "$root" "it names the exception \`file-read\` and counts the calls of \`\"Skill\"\`"

names_no_file="it names the exception \`file-read\` without an \`input_match\`, so a read of any file passes it; name the file with an \`input_match\` on its \`file_path\`"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read")
give_body "$root" "Exception: file-read."
expect_refused "tool_used under file-read without an input_match" "$root" "$names_no_file"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "input_match: ''")
give_body "$root" "Exception: file-read."
expect_refused "tool_used under file-read with an empty input_match, which every read matches" "$root" "$names_no_file"

counts_the_reads="it names the exception \`file-read\` with a \`min\` or a \`max\`; leave both out, since the harness then expects at least one call, and a count of the reads is no outcome"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "$names_the_mode_file" "min: 0")
give_body "$root" "Exception: file-read."
expect_refused "tool_used under file-read with min: 0, which passes a run without a read" "$root" "$counts_the_reads"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "$names_the_mode_file" "min: 2")
give_body "$root" "Exception: file-read."
expect_refused "tool_used under file-read with min: 2, which fails a run that read the file once" "$root" "$counts_the_reads"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "$names_the_mode_file" "max: 3")
give_body "$root" "Exception: file-read."
expect_refused "tool_used under file-read with a max, which fails a run that read the file more often" "$root" "$counts_the_reads"

root=$(tree_with_frontmatter "type: tool_used" "tool: Read" "$names_the_mode_file" "min: 0" "max: 0")
give_body "$root" "Exception: file-read."
expect_refused "tool_used that asserts that no file was read, with the body of file-read" "$root" "$counts_the_reads"

root=$(tree_with_frontmatter "type: regex" "target: transcript" "pattern: 'Still running'")
give_body "$root" "Exception: earlier-reply."
expect_refused "regex on a target that the rule does not name" "$root" "its target is \`\"transcript\"\`; make it \`last_message\`, \`files\` or a file"

root=$(tree_with_frontmatter "type: llm" "focus: trace")
give_body "$root" "PASS if the agent asked before it wrote."
expect_refused "judge on the trace" "$root" "its focus is \`\"trace\"\`; make it \`last_message\` or a file"

root=$(tree_with_frontmatter "type: llm")
give_body "$root" "PASS if the agent asked before it wrote."
expect_refused "judge without a focus" "$root" "its focus is absent; make it \`last_message\` or a file"

root=$(tree_with_frontmatter "type: regex" "pattern: 'an open quote")
expect_refused "frontmatter that is no YAML" "$root" "its frontmatter is no YAML ("

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
echo "PASS if the reply is short." >"$root/$planted"
expect_refused "no frontmatter" "$root" "it has no frontmatter; write its frontmatter as a YAML mapping between two lines of \`---\`"

root=$(tree_with_frontmatter "type: file_exists" "path: 2026-13-45")
expect_refused "frontmatter with a value that YAML reads as a date that does not exist" "$root" "its frontmatter holds a value that YAML cannot read (month must be in 1..12"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
ln -sf missing.md "$root/$planted"
expect_refused "a grader that is a link to a missing file" "$root" "it is no file that can be read (No such file or directory); make it a file, and write its frontmatter as a YAML mapping between two lines of \`---\`"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
rm "$root/$planted"
mkdir "$root/$planted"
expect_refused "a directory with the name of a grader" "$root" "it is no file that can be read (Is a directory); make it a file, and write its frontmatter as a YAML mapping between two lines of \`---\`"

reads_the_order_of_calls=("type: tool_order" "before: { tool: Write }" "after: { tool: Agent }")
type_not_named="its type is \`\"tool_order\"\`, which the rule does not name"

nested_case=plugins/one/evals/group/a-case
root=$(tree_without_a_case)
make_a_case "$root" "$nested_case" prompt.md
plant_a_grader "$root" "$nested_case/graders/planted.md" "${reads_the_order_of_calls[@]}"
expect_one_error "a refused grader in a case two levels below evals/" "$root" "$nested_case/graders/planted.md" "$type_not_named"

deeper_case=plugins/one/evals/group/subgroup/a-case
root=$(tree_without_a_case)
make_a_case "$root" "$deeper_case" case.yaml
plant_a_grader "$root" "$deeper_case/graders/planted.md" "${reads_the_order_of_calls[@]}"
expect_one_error "a refused grader in a case three levels below evals/ that a case.yaml alone makes" "$root" "$deeper_case/graders/planted.md" "$type_not_named"

imagined_case=$a_case/workspace/plugins/imagined/evals/its-case
root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
make_a_case "$root" "$imagined_case" prompt.md
plant_a_grader "$root" "$imagined_case/graders/planted.md" "${reads_the_order_of_calls[@]}"
expect_ok "a refused grader in the eval case of an imagined plugin, under the workspace/ of a case" "$root"

root=$(tree_with_frontmatter "${reads_the_order_of_calls[@]}")
put_on_the_list "$root" "$planted"
expect_ok "a listed grader that the rule refuses" "$root"

root=$(tree_without_a_case)
make_a_case "$root" "$nested_case" prompt.md
plant_a_grader "$root" "$nested_case/graders/planted.md" "${reads_the_order_of_calls[@]}"
put_on_the_list "$root" "$nested_case/graders/planted.md"
expect_ok "a listed grader of a nested case that the rule refuses" "$root"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
put_on_the_list "$root" "$planted"
expect_refused "a listed grader that conforms" "$root" "it conforms and $list still lists it; remove its line from the list"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
gone=$a_case/graders/gone.md
put_on_the_list "$root" "$gone"
expect_one_error "a listed path whose grader is gone" "$root" "$gone" "$list lists it and no grader has that path; remove its line from the list"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
gone=$nested_case/graders/gone.md
put_on_the_list "$root" "$gone"
expect_one_error "a listed path in a nested case whose grader is gone" "$root" "$gone" "$list lists it and no grader has that path; remove its line from the list"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
mkdir -p "$root/$(dirname "$list")"
printf '\xff\xfe\n' >"$root/$list"
expect_one_error "a list that is no UTF-8 text" "$root" "$list" "it is no UTF-8 text; make it a UTF-8 text file with one grader path per line"

root=$(tree_with_frontmatter "type: file_exists" "path: README.md")
mkdir -p "$root/$list"
expect_one_error "a directory with the name of the list" "$root" "$list" "it is no file that can be read (Is a directory); make it a UTF-8 text file with one grader path per line"

if ((failures > 0)); then
  echo "test-validate-graders: $failures failure(s)" >&2
  exit 1
fi
echo "test-validate-graders: ok"

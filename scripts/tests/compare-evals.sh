#!/usr/bin/env bash
# Exercise compare-evals.py against throwaway git repositories, with a stub in
# place of Claude Code, so that no test calls a model. The stub answers
# `claude plugin eval` with the file canned-result.json of the checkout it
# runs in, which differs between the two commits of a fixture. Run through
# `devenv test`.
set -euo pipefail

program=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/compare-evals.py
short_root=/tmp
tmp=$(mktemp -d "$short_root/ce.XXXXXX")
# A sandbox that the stub kept is read-only, as the real one is.
remove() {
  [[ ! -e "$1" ]] || chmod -R u+rwx "$1"
  rm -rf "$1"
}
trap 'remove "$tmp"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
# The checks read the usage line of argparse as plain text, which Python 3.14
# colors under FORCE_COLOR or PYTHON_COLORS=1. PYTHON_COLORS=0 wins over both.
export PYTHON_COLORS=0
unset ANTHROPIC_API_KEY
failures=0

# --- The stub ----------------------------------------------------------------

# The stub does what the real command was measured to do on Claude Code
# 2.1.283. It writes aggregate-result.json and its report into the directory
# that --output-dir names, and exits with the status the checkout asks for
# after it wrote the result. It prints the file canned-progress of the
# checkout on stderr and a table on stdout, unless --json names a file: then
# it writes the result there too and prints neither. Where the progress says
# <checkout>, the stub prints the path of the directory it runs in, without
# symbolic links, as the harness names a case by such a path.
#
# A checkout without a canned result stands for a run that writes none: the
# stub prints the canned progress and the file canned-stdout of the checkout,
# where it has them and --json names no file, and exits with the status the
# checkout asks for, 1 where it asks for none. A canned result without a case
# stands for a filter that matches none: the stub says so and writes a result
# only where --json names a file.
# So no canned result can stand for a partial result without a case, which
# the harness writes, with status 2, under a ceiling of 0 (measured on Claude
# Code 2.1.332 in one run).
# A checkout with the file canned-hang stands for a run that never ends: the
# stub writes its process ID to the file that FAKE_CLAUDE_PID names and stays.
# The stub also writes to the file that FAKE_BUILD_LOG names what the command
# check-pull-request that it finds says, or `none`, which tells the build of
# the environment that it runs in.
# The real command finds a case at each prompt.md under the directory that it
# runs in, in a directory that git ignores (issue 224) and in a dot directory
# too (measured on Claude Code 2.1.325).
# In a checkout with the file canned-paths, the stub writes to the file that
# FAKE_HELD_LOG names what the checkout holds at each path that the file
# names: a symbolic link with where it leads, or a file with its content,
# which it calls executable where it is.
mkdir "$tmp/bin" "$tmp/devenv" "$tmp/tools" "$tmp/empty" "$tmp/store"
cat >"$tmp/bin/claude" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ $* == --version ]]; then
  echo "2.1.325 (Claude Code)"
  exit 0
fi
printf '%s\t%s\n' "$PWD" "$*" >>"$FAKE_CLAUDE_LOG"
printf '%s\t%s\n' "$PWD" "$(check-pull-request 2>/dev/null || echo none)" >>"$FAKE_BUILD_LOG"
shopt -s globstar dotglob nullglob
prompts=(**/prompt.md)
shopt -u globstar dotglob nullglob
printf '%s\t%s\n' "$PWD" "${prompts[*]}" >>"$FAKE_CASES_LOG"
if [[ -f canned-paths ]]; then
  while IFS= read -r path; do
    if [[ -L $path ]]; then
      held="a symbolic link to $(readlink "$path")"
    elif [[ -x $path ]]; then
      held="an executable file: $(<"$path")"
    else
      held="a file: $(<"$path")"
    fi
    printf '%s\t%s: %s\n' "$PWD" "$path" "$held" >>"$FAKE_HELD_LOG"
  done <canned-paths
fi
[[ -z ${FAKE_PROFILE_LINK:-} ]] || ln -sfn "$FAKE_PROFILE_UPDATE" "$FAKE_PROFILE_LINK"
json="" output=evals/results/stub filter="" keep=""
while (($# > 0)); do
  case "$1" in
    --json)
      json=$2
      shift
      ;;
    --keep-temp)
      keep=1
      ;;
    --output-dir)
      output=$2
      shift
      ;;
    --case)
      filter=" matching --case \"$2\""
      shift
      ;;
  esac
  shift
done
if [[ -f canned-hang ]]; then
  echo "$$" >"$FAKE_CLAUDE_PID"
  exec sleep 1000
fi
[[ ! -f canned-signal ]] || kill -s "$(<canned-signal)" "$$"
print_progress() {
  [[ -f canned-progress ]] || return 0
  local progress
  progress=$(<canned-progress)
  echo "${progress//<checkout>/"$(pwd -P)"}" >&2
}
if [[ ! -f canned-result.json ]]; then
  if [[ -z $json ]]; then
    print_progress
    [[ ! -f canned-stdout ]] || echo "$(<canned-stdout)"
  fi
  [[ ! -f canned-exit ]] || exit "$(<canned-exit)"
  exit 1
fi
if jq -e '.cases == []' canned-result.json >/dev/null 2>&1; then
  echo "No eval cases found$filter under $PWD." >&2
  [[ -z $json ]] || cp canned-result.json "$json"
  exit 1
fi
[[ -n $json ]] || print_progress
result=$(<canned-result.json)
while IFS= read -r run; do
  if jq -e --argjson run "$run" 'getpath($run) | has("tracePath")' <<<"$result" >/dev/null; then
    continue
  fi
  sandbox=$(mktemp -d "${TMPDIR:-/tmp}/claude-eval-XXXXXX")
  mkdir "$sandbox/out"
  jq -c --argjson run "$run" 'getpath($run).trace // [] | .[]' <<<"$result" >"$sandbox/out/trace.jsonl"
  result=$(jq --argjson run "$run" --arg trace "$sandbox/out/trace.jsonl" \
    'setpath($run + ["tracePath"]; $trace) | delpaths([$run + ["trace"]])' <<<"$result")
  if [[ -z $keep ]]; then
    rm -rf "$sandbox"
    continue
  fi
  [[ -n $json ]] || echo "  kept temp: $sandbox" >&2
  mkdir -p "$sandbox/sealed/home"
  echo "written by the plugin under test" >"$sandbox/sealed/home/notes.md"
  chmod 000 "$sandbox/sealed"
  chmod 500 "$sandbox"
done < <(jq -c 'path(.cases[]?.arms.with[]?)' canned-result.json)
mkdir -p "$output"
echo "$result" >"$output/aggregate-result.json"
echo "<html></html>" >"$output/report.html"
if [[ -n $json ]]; then
  echo "$result" >"$json"
else
  echo "CASE  SCORE PASS% RUNS COST  NOTES"
fi
echo "Report: $output/report.html" >&2
[[ ! -f canned-exit ]] || exit "$(<canned-exit)"
EOF
chmod +x "$tmp/bin/claude"
export FAKE_CLAUDE_LOG=$tmp/claude.log FAKE_CLAUDE_PID=$tmp/claude.pid FAKE_BUILD_LOG=$tmp/build.log
export FAKE_CASES_LOG=$tmp/cases.log FAKE_HELD_LOG=$tmp/held.log
export FAKE_TASK_PID=$tmp/task.pid

# The stub of devenv does what `devenv shell -- <command>` of devenv 2.4.0 was
# measured to do in a checkout: it writes the git hook shims of the checkout's
# environment into the hooks directory that git names there, prints the tasks
# it runs on stderr, in lines copied from a real run, puts that environment in
# front of the PATH and replaces itself with the command. The shim is the file
# canned-shim of the checkout, copied from one that devenv wrote, with the path
# of the checkout without symbolic links in place of <checkout>. The
# environment is the directory baseline of the checkout. A checkout with the
# file canned-devenv-exit stands for an environment that does not build, and
# one with the file canned-devenv-hang for a task that never ends: the stub
# starts it, writes its own process ID to the file that FAKE_CLAUDE_PID names
# and the task's to the one that FAKE_TASK_PID names, and waits.
cat >"$tmp/devenv/devenv" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ $# -gt 2 && $1 == shell && $2 == -- ]] || exit 2
shift 2
if [[ -f canned-shim ]]; then
  shim=$(<canned-shim)
  echo "${shim//<checkout>/"$(pwd -P)"}" >"$(git rev-parse --path-format=absolute --git-path hooks)/pre-commit"
fi
if [[ -f canned-devenv-hang ]]; then
  sleep 1000 &
  echo "$!" >"$FAKE_TASK_PID"
  echo "$$" >"$FAKE_CLAUDE_PID"
  wait
fi
[[ ! -f canned-devenv-exit ]] || exit "$(<canned-devenv-exit)"
echo "• Running devenv:files:cleanup
✓ Running devenv:files:cleanup in 32.2ms
• Running devenv:files
✓ Running devenv:files in 39.5ms
• Running devenv:git-hooks:install
✓ Running devenv:git-hooks:install in 61.8ms
• Running lyngon:git-hooks:refresh-unused-shims
✓ Running lyngon:git-hooks:refresh-unused-shims in 29.7ms
• Running devenv:enterShell
✓ Running devenv:enterShell in 35.7ms" >&2
PATH=$PWD/baseline:$PATH exec "$@"
EOF
chmod +x "$tmp/devenv/devenv"

# The program and the stubs run with these tools and no others, so that no
# test can reach the real Claude Code or devenv, whatever the PATH of the shell
# that runs it.
for tool in bash chmod cp env git jq ln mkdir mktemp python3 readlink rm sleep; do
  ln -s "$(command -v "$tool")" "$tmp/tools/$tool"
done
with_claude=$tmp/bin:$tmp/devenv:$tmp/tools
without_claude=$tmp/tools
without_devenv=$tmp/bin:$tmp/tools
path=$with_claude

# --- Fixture helpers ---------------------------------------------------------

run_of() {
  jq -n --argjson score "$1" --arg error "$2" \
    '{score: $score, passed: ($score == 1), error: (if $error == "" then null else $error end), graders: []}'
}

case_of() {
  jq -n --arg dir "$1" --argjson score "$2" --argjson runs "$3" --argjson run "$(run_of "$2" "${4:-}")" \
    '{name: ($dir | split("/") | last), dir: $dir, arms: {with: [range($runs) | $run]}, aggregates: {score: $score, passRate: $score}}'
}

# with_grader <name> <verdicts>: the case on stdin with one more grader in its
# runs. The verdicts hold one letter for each run, p for passed and f for
# failed.
with_grader() {
  jq --arg name "$1" --arg verdicts "$2" \
    '.arms.with |= [to_entries[] | .value.graders += [{name: $name, passed: ($verdicts[.key:.key + 1] == "p")}] | .value]'
}

shell_call() {
  jq -n -c --arg id "toolu_$1" --argjson failed "$2" --arg output "$3" '
    {type: "assistant", message: {role: "assistant", content: [{type: "tool_use", id: $id, name: "Bash", input: {command: "git status"}}]}, parent_tool_use_id: null},
    {type: "user", message: {role: "user", content: [{tool_use_id: $id, type: "tool_result", content: $output, is_error: $failed}]}, parent_tool_use_id: null}'
}

trace_of() {
  printf '%s\n' "$@" | jq -s -c .
}

with_traces() {
  jq --argjson traces "$(printf '%s\n' "$@" | jq -s -c .)" '.arms.with |= [to_entries[] | .value.trace = $traces[.key] | .value]'
}

# result <cost> <case>...: a whole result file.
result() {
  local cost=$1
  shift
  printf '%s\n' "$@" | jq -s --argjson cost "$cost" '{schemaVersion: 1, costUsd: $cost, partial: false, cases: .}'
}

# cut_short <reason>: the result on stdin as the harness writes it for a suite
# that it ended before every run started, with its reason. At its cost
# ceiling the harness wrote these two fields with the reason `cost_ceiling`
# and exited with status 2. Its result lacked each case that it did not
# reach, and held the case that it stopped inside with the runs that had
# finished (measured on Claude Code 2.1.332). For another reason the two
# fields are the ones that the documentation of the harness names.
cut_short() {
  jq --arg reason "$1" '.partial = true | .partialReason = $reason'
}

# stopped_at_the_ceiling <ceiling> <cases> <cost>: what the real command
# prints when it stops at its cost ceiling, copied from a run on Claude Code
# 2.1.332 that printed `$0.002`, `2 case(s)` and `$0.00`: its warning, on
# stderr, and the summary below its table, on stdout. It prints a ceiling as
# the number that it read, so `1e-3` came out as `$0.001`.
stopped_at_the_ceiling() {
  cat <<EOF
⚠ cost ceiling \$$1 hit; skipping remaining cases

$2 case(s) · 3s · \$$3 · ⚠ partial (cost ceiling hit)
EOF
}

# passed_the_ceiling: what the real command prints when the last run of its
# suite takes it past its cost ceiling, as a run on Claude Code 2.1.332
# printed it under a ceiling of 0.003. That run cost 0.00383031, exited with
# status 0, and its result held every case and was not partial.
passed_the_ceiling() {
  cat <<'EOF'
⚠ cost ceiling $0.003 exceeded: $0.00 spent by runs already in flight when it was crossed; nothing was skipped

3 case(s) · 4s · $0.00
EOF
}

# progress_of <case name> [<line about the case as a whole>...]: what the real
# command prints on stderr for a case with one run, copied from a run on
# Claude Code 2.1.283. Its lines about the case as a whole come first, such
# as a gated tool that the case lists and the run did not grant, then the run
# with its graders, then the verdict.
progress_of() {
  local name=$1 line
  shift
  for line in "$@"; do
    echo "  $name: $line"
  done
  cat <<EOF
  $name run 1/1: score 1.00  \$0.07
    ✓ names-with-objections (weight 1): judge votes: PASS PASS PASS
    ✓ no-file-written (weight 1): **/* absent as expected
✓ $name  score 1.00  (1 run)  \$0.07
EOF
}

# failed_to_load <path> <error>: what the real command prints on stderr for a
# case whose file it failed to load, copied from a run on Claude Code 2.1.283.
# It names the case by the absolute path of its directory, or of its
# case.yaml where it has one, and leaves the case out of its result. The stub
# puts the checkout in place of <checkout>. These are two of its errors.
failed_to_load() {
  echo "✗ <checkout>/$1: $2"
}
invalid_yaml="prompt.md: invalid YAML frontmatter: YAML Parse error: Unexpected token"
no_graders="invalid case.yaml:   graders: Required"

# no_case_ran: what the real command prints on stdout when a case file failed
# to load and no case that the filter matches loads, copied from a run on
# Claude Code 2.1.283: an empty table and its summary. It writes no result
# then, exits with status 1 and does not say `No eval cases found`. A last
# line, which counts the files that failed to load, is left out.
no_case_ran() {
  cat <<'EOF'

CASE  SCORE PASS% RUNS COST    NOTES

0 case(s) · 0s · $0.00
EOF
}

# commit <repo> <message> [<case>...]: commit the fixture as it stands. The
# commit has the cases that its canned result names and the cases named here,
# which its run gives no result for. A case is a directory with a prompt.md,
# as in a real checkout.
commit() {
  local repo=$1 message=$2 dir
  shift 2
  rm -rf "$repo/plugins"
  {
    printf '%s\n' "$@"
    jq -r '.cases[]?.dir // empty' "$repo/canned-result.json" 2>/dev/null || true
  } | while IFS= read -r dir; do
    [[ -n $dir ]] || continue
    mkdir -p "$repo/$dir"
    echo "A case of the fixture." >"$repo/$dir/prompt.md"
  done
  git -C "$repo" add -A
  git -C "$repo" commit -q -m "$message"
}

# A repository of two commits, each with its own canned result: a case that
# goes from red to green, one that exists only at the first commit, one whose
# score drops over three runs as its graders start to fail, and one that
# exists only at the second. Each commit has the cases that its result names.
# Neither run says anything about a case as a whole. The tag `base` names the
# first commit.
two_commits() {
  local repo
  repo=$(mktemp -d "$tmp/repo.XXXXXX")
  git -C "$repo" init -q -b main
  result 0.25 \
    "$(case_of plugins/one/evals/red-then-green 0 1 | with_grader writes-the-file f)" \
    "$(case_of plugins/one/evals/removed-at-head 1 1 | with_grader writes-the-file p)" \
    "$(case_of plugins/one/evals/stays-green 1 3 | with_grader names-it ppp | with_grader asks-first ppp)" >"$repo/canned-result.json"
  progress_of removed-at-head >"$repo/canned-progress"
  commit "$repo" "chore: base"
  git -C "$repo" tag base
  result 0.5 \
    "$(case_of plugins/two/evals/new-at-head 1 1 | with_grader writes-the-file p)" \
    "$(case_of plugins/one/evals/stays-green 0.6666666666666666 3 | with_grader names-it pff | with_grader asks-first fpp)" \
    "$(case_of plugins/one/evals/red-then-green 1 1 | with_grader writes-the-file p)" >"$repo/canned-result.json"
  progress_of new-at-head >"$repo/canned-progress"
  commit "$repo" "chore: head"
  echo "$repo"
}

# What the real command printed on stderr for a case with a grader whose
# single-quoted pattern holds three dashes in a row, copied from a run on
# Claude Code 2.1.347, with <checkout> in place of the checkout of that run.
# The result of that run lacked the case.
three_dashes=plugins/scratch/evals/says-gamma-with-three-dashes
unexpected_eof="says-the-word.md: invalid YAML frontmatter: YAML Parse error: Unexpected EOF"
three_dashes_failed_to_load="✗ <checkout>/plugins/scratch/evals/says-gamma-with-three-dashes: says-the-word.md: invalid YAML frontmatter: YAML Parse error: Unexpected EOF"

says_alpha=$(case_of plugins/scratch/evals/says-alpha 1 1)
says_beta=$(case_of plugins/scratch/evals/says-beta 1 1)
says_gamma=$(case_of "$three_dashes" 1 1)
says_delta=$(case_of plugins/other/evals/says-delta 1 1)

# A repository of two commits that hold the same files: three cases of the
# plugin scratch, one of the plugin other, a prompt.md in the workspace of a
# case and a prompt.md below the evals/ of a skill, and neither of the last
# two is a case of the marketplace. The run at the first commit, which the tag
# `loads` names, gives a result for the four cases. The run at the second,
# which the tag `fails-to-load` names, gives none for one case of scratch and
# says that it failed to load it. No commit of this repository goes through
# `commit`, which would take the two files that are no case away.
four_cases() {
  local repo directory
  repo=$(mktemp -d "$tmp/repo.XXXXXX")
  git -C "$repo" init -q -b main
  for directory in plugins/scratch/evals/says-alpha plugins/scratch/evals/says-beta "$three_dashes" \
    plugins/other/evals/says-delta plugins/scratch/evals/says-alpha/workspace \
    plugins/scratch/skills/says/evals/says-epsilon; do
    mkdir -p "$repo/$directory"
    echo "A file of the fixture." >"$repo/$directory/prompt.md"
  done
  result 0.4 "$says_alpha" "$says_beta" "$says_gamma" "$says_delta" >"$repo/canned-result.json"
  git -C "$repo" add -A
  git -C "$repo" commit -q -m "chore: four cases"
  git -C "$repo" tag loads
  result 0.25 "$says_alpha" "$says_beta" "$says_delta" >"$repo/canned-result.json"
  echo "$three_dashes_failed_to_load" >"$repo/canned-progress"
  echo 1 >"$repo/canned-exit"
  git -C "$repo" add -A
  git -C "$repo" commit -q -m "chore: a grader that fails to load"
  git -C "$repo" tag fails-to-load
  echo "$repo"
}

# A repository of two commits whose plugin shares files by symbolic link, as
# the plugins of the marketplace share a document of shared/. A skill links a
# document, a tool and a directory. The first commit, which the tag
# `before-the-tool` names, lacks the tool, so its link leads nowhere there, and
# the second commit adds the tool as an executable file. canned-paths names
# the three links. No commit of this repository goes through `commit`, which
# would take the links away.
shared_by_link() {
  local repo skill=plugins/one/skills/review
  repo=$(mktemp -d "$tmp/repo.XXXXXX")
  git -C "$repo" init -q -b main
  mkdir -p "$repo/shared/references" "$repo/$skill" "$repo/plugins/one/evals/reads-the-checklist"
  echo "A case of the fixture." >"$repo/plugins/one/evals/reads-the-checklist/prompt.md"
  echo "The checklist that the skill links." >"$repo/shared/CHECKLIST.md"
  echo "A source of the checklist." >"$repo/shared/references/sources.md"
  ln -s ../../../../shared/CHECKLIST.md "$repo/$skill/CHECKLIST.md"
  ln -s ../../../../shared/check-skill "$repo/$skill/check-skill"
  ln -s ../../../../shared/references "$repo/$skill/references"
  printf '%s\n' "$skill/CHECKLIST.md" "$skill/check-skill" "$skill/references" >"$repo/canned-paths"
  result 0.25 "$(case_of plugins/one/evals/reads-the-checklist 1 1)" >"$repo/canned-result.json"
  git -C "$repo" add -A
  git -C "$repo" commit -q -m "chore: a skill that links shared files"
  git -C "$repo" tag before-the-tool
  echo "echo The skill passes." >"$repo/shared/check-skill"
  chmod +x "$repo/shared/check-skill"
  git -C "$repo" add -A
  git -C "$repo" commit -q -m "chore: the tool that the skill links"
  echo "$repo"
}

sha() {
  git -C "$1" rev-parse "$2"
}

# --- Assertions --------------------------------------------------------------

check() {
  local label=$1
  shift
  if "$@"; then
    echo "ok: $label"
  else
    echo "FAIL: $label"
    failures=$((failures + 1))
  fi
}

equals() {
  [[ "$1" == "$2" ]] || {
    echo "  expected: ${2//$'\n'/$'\n'            }"
    echo "  actual:   ${1//$'\n'/$'\n'            }"
    return 1
  }
}

# A needle may span lines, which grep would read as one pattern for each line.
contains() {
  [[ "$1" == *"$2"* ]] || {
    echo "  missing: ${2//$'\n'/$'\n'           }"
    echo "  in:      ${1//$'\n'/$'\n'           }"
    return 1
  }
}

lacks() {
  [[ "$1" != *"$2"* ]] || {
    echo "  unexpected: $2"
    return 1
  }
}

ends_with() {
  [[ "$1" == *"$2" ]] || {
    echo "  missing at the end: $2"
    echo "  of:                 $1"
    return 1
  }
}

# gone <process ID>: no such process runs any more.
gone() {
  ! kill -0 "$1" 2>/dev/null
}

# compare <repo> <argument>...: run the program in the repository, capturing
# stdout, stderr and the exit code in out, err and code, the stub's calls in
# calls, the builds that its runs found in builds, and what its runs found at
# the paths of canned-paths in held.
# The shell that starts the program is the devenv shell of the repository,
# unless shell_root names another directory, and its Nix store is $tmp/store.
runtime=$tmp/scratch
ln -s scratch "$tmp/link"
mkdir "$tmp/tmpdir"
shell_root=""
compare() {
  local repo=$1 root
  shift
  root=${shell_root:-$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null || echo "$repo")}
  remove "$tmp/scratch" && mkdir "$tmp/scratch"
  : >"$FAKE_CLAUDE_LOG"
  : >"$FAKE_BUILD_LOG"
  : >"$FAKE_CASES_LOG"
  : >"$FAKE_HELD_LOG"
  code=0
  out=$(cd "$repo" && XDG_RUNTIME_DIR=$runtime TMPDIR=$tmp/tmpdir NIX_STORE=$tmp/store DEVENV_ROOT=$root PATH=$path \
    "$program" "$@" 2>"$tmp/stderr" </dev/null) || code=$?
  err=$(<"$tmp/stderr")
  calls=$(<"$FAKE_CLAUDE_LOG")
  builds=$(<"$FAKE_BUILD_LOG")
  cases=$(<"$FAKE_CASES_LOG")
  held=$(<"$FAKE_HELD_LOG")
}

# A command that a script starts in the background ignores SIGINT, so env
# gives every signal back its default. Bash would say that SIGHUP ended the
# program, beside the checks.
signal_when_written() {
  local signal=$1 file=$2 repo=$3 program_pid status=0
  shift 3
  remove "$tmp/scratch" && mkdir "$tmp/scratch"
  : >"$FAKE_CLAUDE_LOG"
  : >"$FAKE_CLAUDE_PID"
  : >"$FAKE_TASK_PID"
  (cd "$repo" && XDG_RUNTIME_DIR=$tmp/scratch TMPDIR=$tmp/tmpdir DEVENV_ROOT=$repo PATH=$path \
    exec env --default-signal "$program" "$@" >/dev/null 2>&1 </dev/null) &
  program_pid=$!
  for _ in {1..100}; do
    [[ ! -s $file ]] || break
    sleep 0.1
  done
  kill -s "$signal" "$program_pid"
  wait "$program_pid" 2>/dev/null || status=$?
  echo "$status"
}

# error_of <stderr>: what the program said when it ended a start with status
# 1, which follows the last line break before its name.
error_of() {
  echo "${1##*$'\n'compare-evals: }"
}

# no_result_at <label> <case>...: the line of the program for each case that
# the start selected at the run and that the run gave no result for.
no_result_at() {
  local label=$1 name
  shift
  for name in "$@"; do
    echo "the eval run at $label gave no result for $name"
  done
}

line_of_run() {
  local lines
  mapfile -t lines <<<"$2"
  if [[ $1 == base ]]; then echo "${lines[0]-}"; else echo "${lines[1]-}"; fi
}

call_at() {
  line_of_run "$1" "$calls"
}

directory_of_call() {
  echo "${1%%$'\t'*}"
}

# grant_of <call>: what one call of the stub grants, which is every word after
# its --allow-tools, or `none` where it has no such option or more than one.
grant_of() {
  local words=${1#*$'\t'}
  if [[ $words != *" --allow-tools "* || $words == *" --allow-tools "*" --allow-tools "* ]]; then
    echo none
    return
  fi
  echo "${words##* --allow-tools }"
}

# held_at <run>: what the checkout of the run held at each path that its
# canned-paths names, when the run started.
held_at() {
  local checkout line
  checkout=$(directory_of_call "$(call_at "$1")")
  while IFS= read -r line; do
    [[ $line != "$checkout"$'\t'* ]] || echo "${line#*$'\t'}"
  done <<<"$held"
}

build_at() {
  line_of_run "$1" "$builds" | cut -f 2
}

cases_at() {
  line_of_run "$1" "$cases" | cut -f 2
}

# hooks <repo>: the git hooks of the repository, each with its content.
hooks() {
  local hook
  for hook in "$1"/.git/hooks/*; do
    printf '%s %s\n' "$(basename "$hook")" "$(sha256sum <"$hook" | cut -c 1-16)"
  done
}

# shim_of <config>: a git hook shim as devenv 2.4.0 writes it, copied from one
# that it wrote, with the configuration that it names. Before 7e4605f the
# baseline had it name the configuration by an absolute path, which here says
# <checkout>.
shim_of() {
  cat <<EOF
#!/bin/sh
# File generated by prek: https://github.com/j178/prek
# ID: 182c10f181da4464a3eec51b83331688

HERE="\$(cd "\$(dirname "\$0")" && pwd)"
PREK="/nix/store/n7cq6kxkq64jgm1bs952ibl64l0181x1-prek-0.4.14/bin/prek"

# Check if the full path to prek is executable, otherwise fallback to PATH
if [ ! -x "\$PREK" ]; then
    PREK="prek"
fi

exec "\$PREK" hook-impl --hook-dir "\$HERE" --script-version 4 --hook-type=pre-commit --config="$1" -- "\$@"
EOF
}

# with_build <repo> <words>: the commit in the repository gets an environment
# whose check-pull-request says the words.
with_build() {
  mkdir -p "$1/baseline"
  printf '#!/usr/bin/env bash\necho "%s"\n' "$2" >"$1/baseline/check-pull-request"
  chmod +x "$1/baseline/check-pull-request"
}

files_under() {
  local file
  shopt -s globstar dotglob nullglob
  for file in "$1"/**; do
    [[ ! -f $file ]] || echo "$file"
  done
  shopt -u globstar dotglob nullglob
}

traces_named_in() {
  local line
  while IFS= read -r line; do
    [[ $line != *", and its trace is kept at "* ]] || echo "${line##*, and its trace is kept at }"
  done <<<"$1"
}

holds() {
  [[ -f $1 ]] || {
    echo "  no file: $1"
    return 1
  }
  equals "$(<"$1")" "$2"
}

nothing_left() {
  local repo=$1 named trace roots=()
  named=$(traces_named_in "${2:-}" | sort)
  while IFS= read -r trace; do
    [[ -z $trace ]] || roots+=("$(cut -d / -f 1 <<<"${trace#"$tmp/scratch/"}")")
  done <<<"$named"
  equals "$(git -C "$repo" worktree list | wc -l)" 1 &&
    equals "$(git -C "$repo" status --porcelain)" "" &&
    equals "$(ls -A "$tmp/scratch")" "$(printf '%s\n' "${roots[@]}" | uniq)" &&
    equals "$(files_under "$tmp/scratch" | sort)" "$named" &&
    equals "$(ls -A "$tmp/tmpdir")" ""
}

kept_root() {
  echo "$tmp/scratch/$(ls -A "$tmp/scratch")"
}

# --- Cases -------------------------------------------------------------------

directory_of() {
  local length=$1 path=$tmp/runtime-
  while ((${#path} < length)); do
    path+=x
  done
  mkdir "$path"
  echo "$path"
}

repo=$(two_commits)
compare "$repo" main~1
check "XDG_RUNTIME_DIR: the sandbox of each run lies in it, not in TMPDIR" contains "$err" "  kept temp: $runtime/compare-evals-"
runtime=""
compare "$repo" main~1
check "no XDG_RUNTIME_DIR: exits 1" equals "$code" 1
check "no XDG_RUNTIME_DIR: starts no run" equals "$calls" ""
check "no XDG_RUNTIME_DIR: says why it needs one and what to set" equals "$err" \
  "compare-evals: the sandbox of each run goes in XDG_RUNTIME_DIR, which is not set, since on Claude Code 2.1.321 and later no shell command of a run whose sandbox lies under /tmp, /var/tmp, /dev/shm or /run/shm can write (issue 161). Start compare-evals with XDG_RUNTIME_DIR set to a directory of yours outside those, such as /run/user/$(id -u)."
runtime=scratch
compare "$repo" main~1
check "a relative XDG_RUNTIME_DIR: exits 1 before any run" equals "$code $calls" "1 "
check "a relative XDG_RUNTIME_DIR: says what it is" contains "$err" \
  "compare-evals: the sandbox of each run goes in XDG_RUNTIME_DIR, which is scratch, no absolute path of a directory, since"
runtime=$tmp/gone
compare "$repo" main~1
check "an XDG_RUNTIME_DIR that does not exist: exits 1 before any run" equals "$code $calls" "1 "
check "an XDG_RUNTIME_DIR that does not exist: says what it is" contains "$err" \
  "which is $tmp/gone, no absolute path of a directory, since"
runtime=$(directory_of 23)
compare "$repo" main~1
check "an XDG_RUNTIME_DIR of 23 bytes: the comparison runs at both commits" equals "$code $(wc -l <<<"$calls")" "0 2"
remove "$runtime"
runtime=$(directory_of 24)
compare "$repo" main~1
check "an XDG_RUNTIME_DIR of 24 bytes: exits 1" equals "$code" 1
check "an XDG_RUNTIME_DIR of 24 bytes: starts no run" equals "$calls" ""
check "an XDG_RUNTIME_DIR of 24 bytes: names the length, the limit and a shorter XDG_RUNTIME_DIR" contains "$err" \
  "bytes long, and the sandbox of a run has room for its sockets only under a TMPDIR of at most 50 bytes, without which every shell command of the run fails. Start compare-evals with an XDG_RUNTIME_DIR of at most 23 bytes, such as /run/user/$(id -u)."
check "an XDG_RUNTIME_DIR of 24 bytes: names the TMPDIR that a run would get" contains "$err" "each run would get the TMPDIR $runtime/compare-evals-"
check "an XDG_RUNTIME_DIR of 24 bytes: says how long it is" contains "$err" ", 51 bytes long,"
check "an XDG_RUNTIME_DIR of 24 bytes: leaves nothing behind" equals "$(ls -A "$runtime")" ""
remove "$runtime"
runtime=$tmp/scratch

repo=$(two_commits)
compare "$repo" main~1
check "two commits: exits 0" equals "$code" 0
kept=$(kept_root)
check "two commits: prints the commits, the version that the harness printed, then each case with its score and runs at base and at head, then the graders that failed and where the trace of each run below 1.00 is kept" equals "$out" "base: $(sha "$repo" main~1) (main~1)
head: $(sha "$repo" main)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 25 USD

case                               base           head
plugins/one/evals/red-then-green   0.00 (1 run)   1.00 (1 run)
plugins/one/evals/removed-at-head  1.00 (1 run)   -
plugins/one/evals/stays-green      1.00 (3 runs)  0.67 (3 runs)
plugins/two/evals/new-at-head      -              1.00 (1 run)

plugins/one/evals/red-then-green at base: grader writes-the-file failed in 1 of 1 runs
plugins/one/evals/red-then-green at base: run 1 of 1 scored 0.00, and its trace is kept at $kept/base/plugins/one/evals/red-then-green/run-1.jsonl
plugins/one/evals/stays-green at head: grader names-it failed in 2 of 3 runs
plugins/one/evals/stays-green at head: grader asks-first failed in 1 of 3 runs
plugins/one/evals/stays-green at head: run 1 of 3 scored 0.67, and its trace is kept at $kept/head/plugins/one/evals/stays-green/run-1.jsonl
plugins/one/evals/stays-green at head: run 2 of 3 scored 0.67, and its trace is kept at $kept/head/plugins/one/evals/stays-green/run-2.jsonl
plugins/one/evals/stays-green at head: run 3 of 3 scored 0.67, and its trace is kept at $kept/head/plugins/one/evals/stays-green/run-3.jsonl

cost: base 0.25 USD, head 0.50 USD"
check "two commits: the progress of a run reaches stderr" contains "$err" "
  new-at-head run 1/1: score 1.00  \$0.07
    ✓ names-with-objections (weight 1): judge votes: PASS PASS PASS
    ✓ no-file-written (weight 1): **/* absent as expected
✓ new-at-head  score 1.00  (1 run)  \$0.07
"
check "two commits: what a run prints on stdout reaches stderr" contains "$err" "
CASE  SCORE PASS% RUNS COST  NOTES
"
check "two commits: one run at each commit" equals "$(wc -l <<<"$calls")" 2
check "two commits: the head run is outside the working tree" lacks "$(directory_of_call "$(call_at head)")" "$repo"
check "two commits: the base run is outside the working tree" lacks "$(directory_of_call "$(call_at base)")" "$repo"
check "two commits: the runs are in two checkouts" \
  lacks "$(directory_of_call "$(call_at head)")" "$(directory_of_call "$(call_at base)")"
check "two commits: the head run is the suite of the checkout, unpublished, without a baseline arm" \
  contains "$(call_at head)" "plugin eval . "
for flag in "--no-publish" "--ablation none" "--trust-plugin" "--scaffold"; do
  check "two commits: the head run passes $flag" contains "$(call_at head)" "$flag"
  check "two commits: the base run passes $flag" contains "$(call_at base)" "$flag"
done
check "two commits: no filter unless asked" lacks "$calls" "--case"
check "two commits: no eval directory unless asked" lacks "$calls" "--eval-dir"
check "two commits: the base run gets 3 runs on sonnet and the default ceiling, and no list of tools, since the operator named no tool" \
  ends_with "$(call_at base)" " --scaffold --runs 3 --model sonnet --max-cost-usd 25.0"
check "two commits: the head run gets 3 runs on sonnet and what the base run left of the ceiling, and no list of tools" \
  ends_with "$(call_at head)" " --scaffold --runs 3 --model sonnet --max-cost-usd 24.75"
check "two commits: nothing is left behind" nothing_left "$repo" "$out"

repo=$(two_commits)
compare "$repo" "$(sha "$repo" main~1)" --case 'red-*' --allow-tools Write 'Bash(git:*)' --runs 1 --model haiku
check "options: exits 0" equals "$code" 0
for option in "--case red-*" "--allow-tools Write Bash(git:*)" "--runs 1" "--model haiku"; do
  check "options: the head run gets $option" contains "$(call_at head)" "$option"
  check "options: the base run gets $option" contains "$(call_at base)" "$option"
done
check "options: a commit given by its hash is named once" contains "$out" "base: $(sha "$repo" main~1)"$'\n'
check "options: the tools that both runs were granted follow the commits and the version of the harness" contains "$out" "head: $(sha "$repo" main)
claude: 2.1.325 (Claude Code)
granted tools: Write, Bash(git:*)
ceiling: 25 USD

case "

# Each --allow-tools adds its list to the grant. A second one that took the
# place of the first would leave a run without a tool that the operator named.
repo=$(two_commits)
compare "$repo" main~1 --allow-tools Write --case 'red-*' --allow-tools 'Bash(git:*)' Edit
check "a second list of tools: the head run gets both lists as one, as the last words of its command" \
  equals "$(grant_of "$(call_at head)")" "Write Bash(git:*) Edit"
check "a second list of tools: the base run gets both lists as one, as the last words of its command" \
  equals "$(grant_of "$(call_at base)")" "Write Bash(git:*) Edit"
check "a second list of tools: the comparison names every tool" contains "$out" "
granted tools: Write, Bash(git:*), Edit
"

repo=$(two_commits)
short=$(git -C "$repo" rev-parse --short main~1)
compare "$repo" --at main~1
check "one commit: exits 0" equals "$code" 0
check "one commit: prints the commit, then each case with its score in a column named by the abbreviated hash, then the graders that failed and where the trace of each run below 1.00 is kept" equals "$out" "at: $(sha "$repo" main~1) (main~1)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 25 USD

case                               $short
plugins/one/evals/red-then-green   0.00 (1 run)
plugins/one/evals/removed-at-head  1.00 (1 run)
plugins/one/evals/stays-green      1.00 (3 runs)

plugins/one/evals/red-then-green at $short: grader writes-the-file failed in 1 of 1 runs
plugins/one/evals/red-then-green at $short: run 1 of 1 scored 0.00, and its trace is kept at $(kept_root)/$short/plugins/one/evals/red-then-green/run-1.jsonl

cost: $short 0.25 USD"
check "one commit: one run" equals "$(wc -l <<<"$calls")" 1
check "one commit: the run is in a clone, outside the working tree" \
  contains "$(directory_of_call "$calls")/" "$runtime/compare-evals-"
check "one commit: the run enters the environment of the commit" contains "$err" "✓ Running devenv:enterShell"
check "one commit: the run gets 3 runs on sonnet and the default ceiling, and no list of tools" \
  ends_with "$calls" " --scaffold --runs 3 --model sonnet --max-cost-usd 25.0"
check "one commit: nothing but the trace that the table names is left behind" nothing_left "$repo" "$out"

shell_root=$tmp/empty
compare "$repo" --at main~1
shell_root=""
check "one commit, from the devenv shell of another directory: exits 0" equals "$code" 0

result 0 >"$repo/canned-result.json"
commit "$repo" "chore: a commit without a case"
compare "$repo" --at main --case 'no-such-case'
check "one commit in which no case ran: exits 1 without a table" equals "$code $out" "1 "
check "one commit in which no case ran: says so" contains "$err" "
compare-evals: no eval case ran at $(git -C "$repo" rev-parse --short main)"

git -C "$repo" rm -q canned-result.json
commit "$repo" "chore: a commit whose run dies"
compare "$repo" --at main
check "one commit whose run gave no result: exits 1 without a table" equals "$code $out" "1 "
check "one commit whose run gave no result: says which run and how it ended" contains "$err" "
compare-evals: the eval run at $(git -C "$repo" rev-parse --short main) wrote no result (devenv shell exited with status 1)"

repo=$(two_commits)
compare "$repo" main~1 --plugin one
check "a plugin: the base run gets its eval directory" \
  contains "$(call_at base)" " --scaffold --eval-dir plugins/one/evals --runs 3 "
check "a plugin: the head run gets its eval directory" \
  contains "$(call_at head)" " --scaffold --eval-dir plugins/one/evals --runs 3 "
compare "$repo" --at main --plugin two --case 'new-*'
check "a plugin and a filter in a start of one commit: the run gets both" \
  ends_with "$calls" " --scaffold --eval-dir plugins/two/evals --case new-* --runs 3 --model sonnet --max-cost-usd 25.0"
check "a plugin and a filter in a start of one commit: the target is the root" \
  contains "$calls" $'\tplugin eval . --output-dir '
for plugin in plugins/one . ..; do
  compare "$repo" main~1 --plugin "$plugin"
  check "a plugin given as the path $plugin: is a usage error that runs nothing" equals "$code $calls" "2 "
  check "a plugin given as the path $plugin: says so" \
    contains "$err" "compare-evals: error: argument --plugin: a plugin is named by its name, not by a path: '$plugin'"
done

# The working tree here gives another score for one case and has lost the
# prompt.md of another case, which keeps only a workspace, and none of it is
# committed.
repo=$(two_commits)
result 0.125 "$(case_of plugins/two/evals/new-at-head 1 1)" "$(case_of plugins/one/evals/red-then-green 0.5 2)" >"$repo/canned-result.json"
rm -r "$repo/plugins/one/evals/stays-green"
mkdir -p "$repo/plugins/one/evals/stays-green/workspace"
echo "A file that a later case reads." >"$repo/plugins/one/evals/stays-green/workspace/notes.md"
echo "# Draft" >"$repo/draft.md"
compare "$repo" main~1
check "uncommitted changes: head is the working tree as it stands" contains "$out" "plugins/one/evals/red-then-green   0.00 (1 run)   0.50 (2 runs)"
check "uncommitted changes: a case that the working tree lost has a dash at head" contains "$out" "
plugins/one/evals/stays-green      1.00 (3 runs)  -
"
check "uncommitted changes: the head line says so" contains "$out" "head: $(sha "$repo" main) with uncommitted changes"
check "uncommitted changes: the working tree is as it was" equals "$(git -C "$repo" status --porcelain)" " M canned-result.json
 D plugins/one/evals/stays-green/prompt.md
?? draft.md
?? plugins/one/evals/stays-green/workspace/"

repo=$(two_commits)
echo /tmp/ >>"$repo/.git/info/exclude"
mkdir -p "$repo/tmp/copy" "$repo/tmp/added" "$repo/plugins/three/evals/not-committed-yet"
cp -R "$repo/plugins" "$repo/tmp/copy/"
echo "A case of the fixture." >"$repo/tmp/added/prompt.md"
git -C "$repo" add --force tmp/added/prompt.md
echo "A case of the fixture." >"$repo/plugins/three/evals/not-committed-yet/prompt.md"
git -C "$repo" add plugins/three/evals/not-committed-yet/prompt.md
echo "A workspace of the case." >"$repo/plugins/three/evals/not-committed-yet/notes.md"
with_the_new_case=$(jq --argjson case "$(case_of plugins/three/evals/not-committed-yet 1 1)" '.cases += [$case]' \
  "$repo/canned-result.json")
echo "$with_the_new_case" >"$repo/canned-result.json"
compare "$repo" main~1
check "an ignored copy of the cases: exits 0" equals "$code" 0
check "an ignored copy of the cases: the head run finds no case in it" lacks "$(cases_at head)" "tmp/copy/"
check "an ignored copy of the cases: the head run finds the case added from an ignored directory" \
  contains "$(cases_at head)" "tmp/added/prompt.md"
check "an ignored copy of the cases: the head run finds the case that is not committed yet" \
  contains "$(cases_at head)" "plugins/three/evals/not-committed-yet/prompt.md"
check "an ignored copy of the cases: the working tree and its index are as they were" \
  equals "$(git -C "$repo" status --porcelain --ignored)" " M canned-result.json
A  plugins/three/evals/not-committed-yet/prompt.md
A  tmp/added/prompt.md
?? plugins/three/evals/not-committed-yet/notes.md
!! tmp/copy/"

repo=$(two_commits)
echo "# Draft" >"$repo/draft.md"
code=$(
  unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
  export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.useConfigOnly GIT_CONFIG_VALUE_0=true
  compare "$repo" main~1
  echo "$code"
)
check "no identity of the operator's: exits 0" equals "$code" 0

# A run has no gated tool that it does not grant, whatever the case lists, and
# the harness says so about a case that lists one. A grader that expects that
# something did not happen then passes whatever the skill does, so the full
# score of red-then-green at head is no proof. At the base commit the run said
# nothing about a case.
not_granted="not granted (missing --allow-tools grant, or a malformed entry)"
repo=$(two_commits)
{
  progress_of red-then-green "$not_granted: Write"
  progress_of stays-green "$not_granted: Write, Bash"
  progress_of new-at-head
} >"$repo/canned-progress"
commit "$repo" "chore: two cases list gated tools"
compare "$repo" main~1
check "a run that lacked a tool: exits 0" equals "$code" 0
check "a run that lacked a tool: what the harness said is counted beside the score" contains "$out" "plugins/one/evals/red-then-green  1.00 (1 run)   1.00 (1 run, 1 note)"
kept=$(kept_root)
check "a run that lacked a tool: the case, the commit and the tool follow the table, ahead of the graders and the kept traces" contains "$out" "

plugins/one/evals/red-then-green at head: $not_granted: Write
plugins/one/evals/stays-green at base: grader names-it failed in 2 of 3 runs
plugins/one/evals/stays-green at base: grader asks-first failed in 1 of 3 runs
plugins/one/evals/stays-green at base: run 1 of 3 scored 0.67, and its trace is kept at $kept/base/plugins/one/evals/stays-green/run-1.jsonl
plugins/one/evals/stays-green at base: run 2 of 3 scored 0.67, and its trace is kept at $kept/base/plugins/one/evals/stays-green/run-2.jsonl
plugins/one/evals/stays-green at base: run 3 of 3 scored 0.67, and its trace is kept at $kept/base/plugins/one/evals/stays-green/run-3.jsonl
plugins/one/evals/stays-green at head: $not_granted: Write, Bash
plugins/one/evals/stays-green at head: grader names-it failed in 2 of 3 runs
plugins/one/evals/stays-green at head: grader asks-first failed in 1 of 3 runs
plugins/one/evals/stays-green at head: run 1 of 3 scored 0.67, and its trace is kept at $kept/head/plugins/one/evals/stays-green/run-1.jsonl"

# The other way round: at head no case lists a gated tool any more.
progress_of red-then-green >"$repo/canned-progress"
commit "$repo" "chore: no case lists a gated tool"
compare "$repo" main~1
check "a tool that only the base run lacked: is named at base" contains "$out" "
plugins/one/evals/red-then-green at base: $not_granted: Write
"
check "a tool that only the base run lacked: is not named at head" lacks "$out" "at head: not granted"

# The program reads none of the harness's words. Whatever the harness says
# about a case as a whole is repeated as it stands.
repo=$(two_commits)
progress_of new-at-head "$not_granted: Artifact" \
  "the Artifact tool is not available inside eval runs; --allow-tools cannot enable it" >"$repo/canned-progress"
commit "$repo" "chore: a case lists a tool that no grant enables"
compare "$repo" main~1
check "a line in other words: is repeated as it stands" contains "$out" "
plugins/two/evals/new-at-head at head: $not_granted: Artifact
plugins/two/evals/new-at-head at head: the Artifact tool is not available inside eval runs; --allow-tools cannot enable it
"
check "a line in other words: is counted like the other" contains "$out" "plugins/two/evals/new-at-head     1.00 (1 run)   1.00 (1 run, 2 notes)"

# The harness refuses an entry of --allow-tools that it cannot grant, says so
# in a line of its own, and the runs go on without the tool (measured on
# Claude Code 2.1.283). Both runs get the grant, so both refuse it. The header
# names the tools that the operator asked for, so each line follows the table
# with its commit.
refused_grant="--allow-tools: refused entry: malformed, a wildcard tool name the child does not support, or a tool never available in an evaluation (Monitor, EnterWorktree, ExitWorktree): Monitor"
repo=$(two_commits)
echo "✗ $refused_grant" >"$repo/canned-progress"
echo 1 >"$repo/canned-exit"
commit "$repo" "chore: a commit whose run refuses a grant"
git -C "$repo" tag refusing
echo "A change at head." >"$repo/notes.md"
commit "$repo" "chore: a head whose run refuses the grant too"
compare "$repo" refusing --allow-tools Monitor Write
check "a refused grant: exits 0" equals "$code" 0
check "a refused grant: the header names the tools that were asked for" contains "$out" "
granted tools: Monitor, Write
"
check "a refused grant: each line follows the table, with its commit, the base first" contains "$out" "

the eval run at base said $refused_grant
the eval run at head said $refused_grant

"

# A filter that matches no case at a commit is not a run that died: the
# harness says so, and writes no result. The directory of the case is there
# already, with a workspace and without a prompt.md, so it is no case yet.
repo=$(two_commits)
result 0 >"$repo/canned-result.json"
commit "$repo" "chore: a commit without the case"
mkdir -p "$repo/plugins/two/evals/new-at-head/workspace"
echo "A file that a later case reads." >"$repo/plugins/two/evals/new-at-head/workspace/notes.md"
git -C "$repo" add -A
git -C "$repo" commit -q -m "chore: a workspace for a later case"
git -C "$repo" tag without-the-case
result 0.5 "$(case_of plugins/two/evals/new-at-head 1 1)" >"$repo/canned-result.json"
commit "$repo" "chore: the case"
compare "$repo" without-the-case --case 'new-*'
check "no case at the base commit: exits 0" equals "$code" 0
check "no case at the base commit: the case has a dash there" contains "$out" "plugins/two/evals/new-at-head  -     1.00 (1 run)"
check "no case at the base commit: the base run cost nothing" contains "$out" "cost: base 0.00 USD, head 0.50 USD"
check "no case at the base commit: nothing is left behind" nothing_left "$repo" "$out"

# Nor is it one when a case file of that commit fails to load. The harness
# then prints an empty table and its summary in place of the words, and
# writes no result. Under --case it names a file whose case the filter leaves
# out, as here at the base commit (measured on Claude Code 2.1.283).
repo=$(two_commits)
rm "$repo/canned-result.json"
failed_to_load plugins/one/evals/stays-green "$invalid_yaml" >"$repo/canned-progress"
no_case_ran >"$repo/canned-stdout"
commit "$repo" "chore: a commit without the case and with a file that fails to load" plugins/one/evals/stays-green
git -C "$repo" tag without-the-case
result 0.5 "$(case_of plugins/two/evals/new-at-head 1 1)" >"$repo/canned-result.json"
rm "$repo/canned-progress" "$repo/canned-stdout"
commit "$repo" "chore: the case" plugins/one/evals/stays-green
compare "$repo" without-the-case --case 'new-*'
check "no case at the base commit, and a file that fails to load there: exits 0" equals "$code" 0
check "no case at the base commit, and a file that fails to load there: the case has a dash there, and the file is named" equals "$out" "base: $(sha "$repo" without-the-case) (without-the-case)
head: $(sha "$repo" main)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 25 USD

case                           base  head
plugins/two/evals/new-at-head  -     1.00 (1 run)

the eval run at base failed to load plugins/one/evals/stays-green: $invalid_yaml

cost: base 0.00 USD, head 0.50 USD"
check "no case at the base commit, and a file that fails to load there: nothing is left behind" nothing_left "$repo" "$out"

# When the one case that the filter matches fails to load, no case runs at
# either commit. There is no comparison then, as for a filter that matches
# nothing, and the error names the file that failed to load and then the case.
repo=$(two_commits)
result 0 >"$repo/canned-result.json"
commit "$repo" "chore: a commit without the case"
git -C "$repo" tag without-the-case
rm "$repo/canned-result.json"
failed_to_load plugins/two/evals/new-at-head "$invalid_yaml" >"$repo/canned-progress"
no_case_ran >"$repo/canned-stdout"
commit "$repo" "chore: the case, whose file fails to load" plugins/two/evals/new-at-head
compare "$repo" without-the-case --case 'new-*'
check "no case at either commit, and a file that fails to load at head: exits 1" equals "$code" 1
check "no case at either commit, and a file that fails to load at head: prints no table" equals "$out" ""
check "no case at either commit, and a file that fails to load at head: the error names the file, then the case that the start selected" equals "$(error_of "$err")" "no eval case ran at base or at head
the eval run at head failed to load plugins/two/evals/new-at-head: $invalid_yaml
the eval run at head gave no result for plugins/two/evals/new-at-head"
check "no case at either commit, and a file that fails to load at head: nothing is left behind" nothing_left "$repo" "$out"

# The likelier case: the file of the case that the filter names fails to load
# at head, after the base run scored it. The base score stays, the line of the
# harness says why head has none, and the start fails for the case.
repo=$(two_commits)
rm "$repo/canned-result.json"
failed_to_load plugins/one/evals/red-then-green "$invalid_yaml" >"$repo/canned-progress"
no_case_ran >"$repo/canned-stdout"
commit "$repo" "chore: the file of the case fails to load" plugins/one/evals/red-then-green
compare "$repo" base --case 'red-*'
check "the file of the filtered case fails to load at head: exits 1 and names the case" \
  equals "$code $(error_of "$err")" "1 the eval run at head gave no result for plugins/one/evals/red-then-green"
check "the file of the filtered case fails to load at head: the base score stays, beside no result" contains "$out" "
plugins/one/evals/red-then-green   0.00 (1 run)   no result
"
check "the file of the filtered case fails to load at head: both lines follow the table, the one of the harness first" contains "$out" "

the eval run at head failed to load plugins/one/evals/red-then-green: $invalid_yaml
the eval run at head gave no result for plugins/one/evals/red-then-green

"

# A suite that the harness ends before its first case finished prints the
# same summary, marked partial, writes no result and exits with another
# status: 143 here, where it got SIGTERM (measured on Claude Code 2.1.283).
# That run died.
repo=$(two_commits)
rm "$repo/canned-result.json"
failed_to_load plugins/one/evals/stays-green "$invalid_yaml" >"$repo/canned-progress"
cat >"$repo/canned-stdout" <<'EOF'

CASE  SCORE PASS% RUNS COST    NOTES

0 case(s) · 0s · $0.00 · ⚠ partial (interrupted)
EOF
echo 143 >"$repo/canned-exit"
commit "$repo" "chore: a head whose run is ended before its first case" plugins/one/evals/stays-green
compare "$repo" base
check "a suite ended before its first case: exits 1" equals "$code" 1
check "a suite ended before its first case: is a run that wrote no result" contains "$err" "compare-evals: the eval run at head wrote no result (claude exited with status 143)"

# A run error is the harness's word for a run it refused or cut short. Three
# runs of one case ended in two of them here, for the same reason.
refusal="the Bash sandbox cannot reliably exclude it"
repo=$(two_commits)
needs_bash=$(case_of plugins/one/evals/needs-bash 0.3333333333333333 3 "$refusal" | jq '.arms.with[0].error = null')
result 0 "$needs_bash" "$(case_of plugins/one/evals/red-then-green 1 1)" >"$repo/canned-result.json"
commit "$repo" "chore: a case with run errors"
compare "$repo" base
check "run errors: exits 0" equals "$code" 0
check "run errors: are counted beside the score" contains "$out" "plugins/one/evals/needs-bash       -              0.33 (3 runs, 2 errors)"
check "run errors: a case without one is unmarked" contains "$out" "plugins/one/evals/red-then-green   0.00 (1 run)   1.00 (1 run)"
check "run errors: the reason follows the table, once" equals "$(grep -c -F -- "$refusal" <<<"$out")" 1
check "run errors: the reason names its case and commit" contains "$out" "
plugins/one/evals/needs-bash at head: run error: $refusal
"
check "run errors: the harness says that it kept the sandbox of such a run" contains "$err" "  kept temp: "
check "run errors: that sandbox is removed too" nothing_left "$repo" "$out"
progress_of needs-bash "$not_granted: Bash" >"$repo/canned-progress"
commit "$repo" "chore: the harness says that the case lacked a tool"
compare "$repo" base
check "run errors beside a note: both are counted, the note first" contains "$out" "plugins/one/evals/needs-bash       -              0.33 (3 runs, 1 note, 2 errors)"

repo=$(two_commits)
result 0 "$(case_of plugins/one/evals/red-then-green 0 1 "run hit the turn cap")" >"$repo/canned-result.json"
commit "$repo" "chore: a case with one run error"
compare "$repo" base
check "one run error: is counted in the singular" contains "$out" "plugins/one/evals/red-then-green   0.00 (1 run)   0.00 (1 run, 1 error)"

repo=$(two_commits)
seed_failed="scaffold failed (exit 1): "
result 0 "$(case_of plugins/one/evals/red-then-green 0 1 "$seed_failed" | jq '.arms.with[0].tracePath = ""')" \
  >"$repo/canned-result.json"
commit "$repo" "chore: a case whose seed script failed"
compare "$repo" base
check "a run without a trace: exits 0" equals "$code" 0
check "a run without a trace: is counted as an error" contains "$out" "plugins/one/evals/red-then-green   0.00 (1 run)   0.00 (1 run, 1 error)"

sandbox_failed=$'Exit code 1\nbwrap: Can\'t mkdir parents for /run/secrets.d/1: Permission denied'
not_a_repository=$'Exit code 128\nfatal: not a git repository (or any of the parent directories): .git'
broken=$(trace_of "$(shell_call 1 true "$sandbox_failed")" "$(shell_call 2 true "$sandbox_failed")")
working=$(trace_of "$(shell_call 1 true "$not_a_repository")" "$(shell_call 2 false "On branch main")")
repo=$(two_commits)
result 0 \
  "$(case_of plugins/one/evals/needs-bash 0 3 | with_traces "$broken" "$broken" "$working")" \
  "$(case_of plugins/one/evals/red-then-green 1 1 | with_traces "$working")" >"$repo/canned-result.json"
commit "$repo" "chore: runs in which every shell command failed"
compare "$repo" base
check "failed shells: exits 0" equals "$code" 0
check "failed shells: a run in which every shell command failed is counted beside the score" contains "$out" \
  "plugins/one/evals/needs-bash       -              0.00 (3 runs, 2 failed shells)"
check "failed shells: a run in which a shell command worked is unmarked" contains "$out" \
  "plugins/one/evals/red-then-green   0.00 (1 run)   1.00 (1 run)"
check "failed shells: what the first command of such a run said follows the table, once" contains "$out" "

plugins/one/evals/needs-bash at head: every shell command failed in 2 of 3 runs, the first ending in: bwrap: Can't mkdir parents for /run/secrets.d/1: Permission denied
"
check "failed shells: every sandbox is removed" nothing_left "$repo" "$out"

read_only=$'Exit code 128\nfatal: Unable to create \'/tmp/claude-eval-maGtG6/home/cwd/.git/index.lock\': Read-only file system'
zsh_read_only=$'Exit code 1\nzsh:1: read-only file system: /tmp/claude-eval-xARfaW/tmp/claude-1000/cwd-19af'
reads_work=$(trace_of "$(shell_call 1 false "On branch main")" "$(shell_call 2 true "$read_only")")
quotes_it=$(trace_of "$(shell_call 1 false "and every write ends in Read-only file system")")
repo=$(two_commits)
result 0 \
  "$(case_of plugins/one/evals/needs-bash 0 3 | with_traces "$reads_work" "$reads_work" "$quotes_it")" \
  "$(case_of plugins/one/evals/red-then-green 1 1 | with_traces "$(trace_of "$(shell_call 1 true "$zsh_read_only")")")" \
  >"$repo/canned-result.json"
commit "$repo" "chore: runs whose shell commands read and could not write"
compare "$repo" base
check "read-only shells: exits 0" equals "$code" 0
check "read-only shells: a run whose reads worked and whose writes failed is counted beside the score" contains "$out" \
  "plugins/one/evals/needs-bash       -              0.00 (3 runs, 2 read-only shells)"
check "read-only shells: the first line that said so follows the table, once" contains "$out" "
plugins/one/evals/needs-bash at head: a shell command could not write in 2 of 3 runs, the first saying: fatal: Unable to create '/tmp/claude-eval-maGtG6/home/cwd/.git/index.lock': Read-only file system
"
check "read-only shells: a run in which every shell command failed so counts as both" contains "$out" \
  "plugins/one/evals/red-then-green   0.00 (1 run)   1.00 (1 run, 1 failed shell, 1 read-only shell)"
check "read-only shells: the words of zsh count too" contains "$out" \
  "plugins/one/evals/red-then-green at head: a shell command could not write in 1 of 1 runs, the first saying: zsh:1: read-only file system: /tmp/claude-eval-xARfaW/tmp/claude-1000/cwd-19af"
check "read-only shells: every sandbox is removed" nothing_left "$repo" "$out"

passed=$(trace_of "$(shell_call 1 false "On branch main")")
failed=$(trace_of "$(shell_call 1 true "$not_a_repository")")
repo=$(two_commits)
result 0.5 "$(case_of plugins/one/evals/red-then-green 0.5 2 | with_grader writes-the-file pf |
  with_traces "$passed" "$failed" | jq '.arms.with[0].score = 1 | .arms.with[1].score = 0')" >"$repo/canned-result.json"
commit "$repo" "chore: a case whose second run fails a grader"
compare "$repo" base
check "a run below 1.00: exits 0" equals "$code" 0
check "a run below 1.00: the comparison names where its trace is kept, below the graders of its case" contains "$out" "
plugins/one/evals/red-then-green at head: grader writes-the-file failed in 1 of 2 runs
plugins/one/evals/red-then-green at head: run 2 of 2 scored 0.00, and its trace is kept at $runtime/"
check "a run below 1.00: its trace is still there after the comparison, as the run wrote it" \
  holds "$(traces_named_in "$(grep -F "red-then-green at head: run 2 of 2 " <<<"$out")")" "$(jq -c '.[]' <<<"$failed")"
check "a run below 1.00 at the base commit: its trace is kept too" \
  contains "$out" "plugins/one/evals/red-then-green at base: run 1 of 1 scored 0.00, and its trace is kept at $runtime/"
check "a run at 1.00: keeps no trace" lacks "$out" "run 1 of 2"
check "a run below 1.00: nothing but the traces that the comparison names is left behind" nothing_left "$repo" "$out"
check "a run below 1.00: the comparison names the trace of each run below 1.00 and no other" \
  equals "$(traces_named_in "$out" | wc -l)" 2

repo=$(two_commits)
gone=$tmp/gone/out/trace.jsonl
result 0 "$(case_of plugins/one/evals/red-then-green 1 1 | jq --arg trace "$gone" '.arms.with[0].tracePath = $trace')" \
  >"$repo/canned-result.json"
commit "$repo" "chore: a run whose trace is gone"
compare "$repo" base
check "a trace that cannot be read: exits 1" equals "$code" 1
check "a trace that cannot be read: says which" contains "$err" \
  "compare-evals: the trace of a run at head cannot be read: [Errno 2] No such file or directory: '$gone'"
check "a trace that cannot be read: keeps the table of the base run" contains "$out" "plugins/one/evals/red-then-green   0.00 (1 run)"

repo=$(two_commits)
echo 1 >"$repo/canned-exit"
commit "$repo" "chore: a suite with a case below the threshold"
compare "$repo" base
check "a suite below the threshold: still prints the table" contains "$out" "plugins/one/evals/red-then-green   0.00 (1 run)   1.00 (1 run)"
check "a suite below the threshold: exits 0" equals "$code" 0

# The harness ends a suite before every run started when it is interrupted,
# when its credential is rejected and at a cost ceiling. Its result then says
# that it is partial and why, and lacks each case that did not run. The dash
# is for a case that the commit does not have, so a case that the commit has
# and its run did not reach gets words of its own, and fails the start. Here
# the head run reached two of the three cases of the head commit, and that
# commit does not have a fourth case, which the base run scored.
repo=$(two_commits)
result 0.4 \
  "$(case_of plugins/two/evals/new-at-head 1 1 | with_grader writes-the-file p)" \
  "$(case_of plugins/one/evals/red-then-green 1 1 | with_grader writes-the-file p)" | cut_short interrupted >"$repo/canned-result.json"
echo 130 >"$repo/canned-exit"
commit "$repo" "chore: a head whose run is cut short" plugins/one/evals/stays-green
compare "$repo" base
check "a suite cut short: exits 1 and names the case that the run did not reach" \
  equals "$code $(error_of "$err")" "1 the eval run at head gave no result for plugins/one/evals/stays-green"
check "a suite cut short: a line below the table names the commit and the harness's reason, and a case that the run did not reach is told from one that the commit does not have and named" equals "$out" "base: $(sha "$repo" base) (base)
head: $(sha "$repo" main)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 25 USD

case                               base           head
plugins/one/evals/red-then-green   0.00 (1 run)   1.00 (1 run)
plugins/one/evals/removed-at-head  1.00 (1 run)   -
plugins/one/evals/stays-green      1.00 (3 runs)  no result
plugins/two/evals/new-at-head      -              1.00 (1 run)

the eval run at head was cut short (interrupted)
the eval run at head gave no result for plugins/one/evals/stays-green

plugins/one/evals/red-then-green at base: grader writes-the-file failed in 1 of 1 runs
plugins/one/evals/red-then-green at base: run 1 of 1 scored 0.00, and its trace is kept at $(kept_root)/base/plugins/one/evals/red-then-green/run-1.jsonl

cost: base 0.25 USD, head 0.40 USD"

repo=$(two_commits)
result 0.1 "$(case_of plugins/one/evals/red-then-green 0 1)" | cut_short interrupted >"$repo/canned-result.json"
echo 130 >"$repo/canned-exit"
commit "$repo" "chore: a commit whose run is cut short" plugins/one/evals/stays-green
git -C "$repo" tag cut-short
result 25.02 "$(case_of plugins/one/evals/red-then-green 1 1)" "$(case_of plugins/one/evals/stays-green 1 3)" |
  cut_short cost_ceiling >"$repo/canned-result.json"
stopped_at_the_ceiling 24.9 2 25.02 >"$repo/canned-progress"
echo 2 >"$repo/canned-exit"
commit "$repo" "chore: a head whose run is cut short too"
compare "$repo" cut-short
check "both suites cut short: exits 1 for the case that the base run did not reach" \
  equals "$code $(error_of "$err")" "1 the eval run at base gave no result for plugins/one/evals/stays-green"
check "both suites cut short: each has its line, the base first, with the case that it did not reach" contains "$out" "

the eval run at base was cut short (interrupted)
the eval run at base gave no result for plugins/one/evals/stays-green
the eval run at head was cut short (cost_ceiling)

plugins/one/evals/red-then-green at base: run 1 of 1"
check "both suites cut short: a case that the base commit has and its run did not reach has no dash there" contains "$out" "
plugins/one/evals/stays-green     no result     1.00 (3 runs)
"

repo=$(two_commits)
compare "$repo" main~1 --max-cost-usd 0.251
check "a named ceiling: exits 0" equals "$code" 0
check "a named ceiling: the header names it, also below a cent" contains "$out" "
granted tools: none
ceiling: 0.251 USD

"
check "a named ceiling: the base run gets it" ends_with "$(call_at base)" " --max-cost-usd 0.251"
check "a named ceiling: the head run gets what the base run left, as the number that reads back the same" \
  ends_with "$(call_at head)" " --max-cost-usd 0.0010000000000000009"

repo=$(two_commits)
result 10.44 "$(case_of plugins/one/evals/red-then-green 1 3)" "$(case_of plugins/one/evals/stays-green 1 3)" \
  "$(case_of plugins/two/evals/new-at-head 1 3)" "$(case_of plugins/two/evals/stopped-inside 1 1)" |
  cut_short cost_ceiling >"$repo/canned-result.json"
stopped_at_the_ceiling 10 4 10.44 >"$repo/canned-progress"
echo 2 >"$repo/canned-exit"
commit "$repo" "chore: a commit whose run passes a ceiling of 10"
compare "$repo" main --max-cost-usd 10
price="a run of a case cost 1.04 USD on average at base (10 runs of 4 cases), and a start under a higher ceiling pays for every case again"
check "a base run past the ceiling: exits 1" equals "$code" 1
check "a base run past the ceiling: gets the whole ceiling" ends_with "$(call_at base)" " --max-cost-usd 10.0"
check "a base run past the ceiling: the head run does not start" equals "$(call_at head)" ""
not_reached_at_head=$(no_result_at head plugins/one/evals/red-then-green plugins/one/evals/stays-green \
  plugins/two/evals/new-at-head plugins/two/evals/stopped-inside)
check "a base run past the ceiling: the error says what the base run cost, the ceiling, and what a run of a case cost, and names each case that the start selected at head" equals "$(error_of "$err")" "the eval run at head did not start: the eval run at base cost 10.44 USD, and the ceiling of this start is 10 USD
$price
$not_reached_at_head"
check "a base run past the ceiling: prints the table of the base run, which was paid for, and why there is no other" equals "$out" "base: $(sha "$repo" main) (main)
head: $(sha "$repo" main)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 10 USD

case                              base
plugins/one/evals/red-then-green  1.00 (3 runs)
plugins/one/evals/stays-green     1.00 (3 runs)
plugins/two/evals/new-at-head     1.00 (3 runs)
plugins/two/evals/stopped-inside  1.00 (1 run)

the eval run at base was cut short (cost_ceiling)
the eval run at head did not start: the eval run at base cost 10.44 USD, and the ceiling of this start is 10 USD
$price
$not_reached_at_head

cost: base 10.44 USD"

short=$(git -C "$repo" rev-parse --short main)
compare "$repo" --at main --max-cost-usd 10
check "one commit that the harness cut short at a named ceiling, with a result for each of its cases: exits 0" \
  equals "$code" 0
check "one commit that the harness cut short at a named ceiling: the run gets the ceiling" \
  ends_with "$calls" " --max-cost-usd 10.0"
check "one commit that the harness cut short at a named ceiling: the header names the ceiling" contains "$out" "
ceiling: 10 USD

case                              $short
"
check "one commit that the harness cut short at a named ceiling: a line below the table gives the harness's reason" contains "$out" "

the eval run at $short was cut short (cost_ceiling)

cost: $short 10.44 USD"

stopped_at_the_ceiling 10.44 4 10.44 >"$repo/canned-progress"
commit "$repo" "chore: a commit whose run spends a ceiling of 10.44"
compare "$repo" main --max-cost-usd 10.44
check "a base run that spent the ceiling exactly: exits 1 without a head run" equals "$code $(call_at head)" "1 "
check "a base run that spent the ceiling exactly: says so below the table of the base run" contains "$out" "
the eval run at head did not start: the eval run at base cost 10.44 USD, and the ceiling of this start is 10.44 USD
$price
$not_reached_at_head

cost: base 10.44 USD"

result 10.44 "$(case_of plugins/one/evals/red-then-green 0 0)" >"$repo/canned-result.json"
commit "$repo" "chore: a commit whose result holds a case without a run"
compare "$repo" main --max-cost-usd 10
check "a base run past the ceiling without a run of a case: exits 1 and names no price" equals "$code $(grep -c "on average" <<<"$out")" "1 0"
check "a base run past the ceiling without a run of a case: says why the head run did not start" contains "$out" "
the eval run at head did not start: the eval run at base cost 10.44 USD, and the ceiling of this start is 10 USD
the eval run at head gave no result for plugins/one/evals/red-then-green

cost: base 10.44 USD"

repo=$(two_commits)
result 0.00383031 "$(case_of plugins/one/evals/red-then-green 1 1)" "$(case_of plugins/one/evals/stays-green 1 1)" \
  "$(case_of plugins/two/evals/new-at-head 1 1)" >"$repo/canned-result.json"
passed_the_ceiling >"$repo/canned-progress"
commit "$repo" "chore: a commit whose last run passes a ceiling of 0.003"
compare "$repo" main --max-cost-usd 0.003
check "a base run past the ceiling with a whole result: exits 1 without a head run" equals "$code $(call_at head)" "1 "
check "a base run past the ceiling with a whole result: says so below the table of the base run" contains "$out" "
plugins/two/evals/new-at-head     1.00 (1 run)

the eval run at head did not start: the eval run at base cost 0.00 USD, and the ceiling of this start is 0.003 USD
a run of a case cost 0.00 USD on average at base (3 runs of 3 cases), and a start under a higher ceiling pays for every case again
$(no_result_at head plugins/one/evals/red-then-green plugins/one/evals/stays-green plugins/two/evals/new-at-head)

cost: base 0.00 USD"

# A whole result can lack a case that the commit has too: the harness leaves
# out each case whose file it failed to load, says so on stderr and exits
# with status 1 (measured on Claude Code 2.1.283). Here the file of a case
# that the base run scored fails to load at head, and so does the case.yaml
# of the case that is new at head, which then has a result at neither commit.
# The start selected both at head, so each has a row and a line, and the
# start fails.
repo=$(two_commits)
result 0.4 "$(case_of plugins/one/evals/red-then-green 1 1)" >"$repo/canned-result.json"
{
  failed_to_load plugins/one/evals/stays-green "$invalid_yaml"
  failed_to_load plugins/two/evals/new-at-head/case.yaml "$no_graders"
} >"$repo/canned-progress"
echo 1 >"$repo/canned-exit"
commit "$repo" "chore: a head with case files that fail to load" \
  plugins/one/evals/stays-green plugins/two/evals/new-at-head
compare "$repo" base
check "case files that failed to load: exits 1 and names each case" equals "$code $(error_of "$err")" \
  "1 $(no_result_at head plugins/one/evals/stays-green plugins/two/evals/new-at-head)"
check "case files that failed to load: each line of the harness follows the table with its commit and the case from the root, then each case that the start selected and the run gave no result for, and a case that the commit has is told from one that it does not have" equals "$out" "base: $(sha "$repo" base) (base)
head: $(sha "$repo" main)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 25 USD

case                               base           head
plugins/one/evals/red-then-green   0.00 (1 run)   1.00 (1 run)
plugins/one/evals/removed-at-head  1.00 (1 run)   -
plugins/one/evals/stays-green      1.00 (3 runs)  no result
plugins/two/evals/new-at-head      -              no result

the eval run at head failed to load plugins/one/evals/stays-green: $invalid_yaml
the eval run at head failed to load plugins/two/evals/new-at-head/case.yaml: $no_graders
the eval run at head gave no result for plugins/one/evals/stays-green
the eval run at head gave no result for plugins/two/evals/new-at-head

plugins/one/evals/red-then-green at base: grader writes-the-file failed in 1 of 1 runs
plugins/one/evals/red-then-green at base: run 1 of 1 scored 0.00, and its trace is kept at $(kept_root)/base/plugins/one/evals/red-then-green/run-1.jsonl

cost: base 0.25 USD, head 0.40 USD"
compare "$repo/plugins" base
check "case files that failed to load: are found from a directory below the root too" contains "$out" "
plugins/one/evals/stays-green      1.00 (3 runs)  no result
plugins/two/evals/new-at-head      -              no result

the eval run at head failed to load plugins/one/evals/stays-green: $invalid_yaml
"

# At the base commit the harness names a case by its path in the checkout of
# that commit, a temporary directory that is gone when the comparison is
# read. That path has no symbolic link in it, even where the run starts from
# one (measured on Claude Code 2.1.283), and here the temporary directory is
# reached through one.
repo=$(two_commits)
result 0.5 "$(case_of plugins/two/evals/new-at-head 1 1)" >"$repo/canned-result.json"
failed_to_load plugins/one/evals/red-then-green "$invalid_yaml" >"$repo/canned-progress"
echo 1 >"$repo/canned-exit"
commit "$repo" "chore: a commit with a case file that fails to load" plugins/one/evals/red-then-green
git -C "$repo" tag fails-to-load
result 0.5 "$(case_of plugins/two/evals/new-at-head 1 1)" "$(case_of plugins/one/evals/red-then-green 1 1)" >"$repo/canned-result.json"
rm "$repo/canned-progress" "$repo/canned-exit"
commit "$repo" "chore: the file loads again"
runtime=$tmp/link
compare "$repo" fails-to-load
runtime=$tmp/scratch
check "a case file that failed to load at the base commit: exits 1 and names the case" \
  equals "$code $(error_of "$err")" "1 the eval run at base gave no result for plugins/one/evals/red-then-green"
check "a case file that failed to load at the base commit: is named from the root, also behind a symbolic link" contains "$out" "

the eval run at base failed to load plugins/one/evals/red-then-green: $invalid_yaml
the eval run at base gave no result for plugins/one/evals/red-then-green

cost:"
check "a case file that failed to load at the base commit: nothing is left behind" nothing_left "$repo" "$out"

# A suite can fail to load a file and be cut short too. Both lines name its
# commit, in the order the harness met the two: the file before the runs. The
# line of the program for the case follows them.
repo=$(two_commits)
result 0.4 "$(case_of plugins/one/evals/red-then-green 1 1)" | cut_short interrupted >"$repo/canned-result.json"
failed_to_load plugins/two/evals/new-at-head "$invalid_yaml" >"$repo/canned-progress"
echo 130 >"$repo/canned-exit"
commit "$repo" "chore: a head that fails to load a file and is cut short" plugins/two/evals/new-at-head
compare "$repo" base
check "a case file that failed to load in a suite cut short: exits 1 and names the case" \
  equals "$code $(error_of "$err")" "1 the eval run at head gave no result for plugins/two/evals/new-at-head"
check "a case file that failed to load in a suite cut short: comes first" contains "$out" "

the eval run at head failed to load plugins/two/evals/new-at-head: $invalid_yaml
the eval run at head was cut short (interrupted)
the eval run at head gave no result for plugins/two/evals/new-at-head

"

repo=$(two_commits)
result 0.5 "$(case_of one/evals/red-then-green 1 1)" >"$repo/canned-result.json"
compare "$repo" base
check "a path that names no case at head: exits 1" equals "$code" 1
check "a path that names no case at head: names the path" contains "$err" "compare-evals: the result at head names the case one/evals/red-then-green, which holds no prompt.md at its commit"
check "a path that names no case at head: keeps no trace of the base run, though a run of it scored below 1.00" \
  equals "$(ls -A "$tmp/scratch")" ""
git -C "$repo" commit -q -a -m "chore: a result that names no case of its commit"
compare "$repo" main
check "a path that names no case at base: exits 1 after the base run, before the head run" \
  equals "$code $(wc -l <<<"$calls")" "1 1"
check "a path that names no case at base: names the path" contains "$err" "compare-evals: the result at base names the case one/evals/red-then-green, which holds no prompt.md at its commit"

# A result that does not say whether it is partial is not taken for a whole
# one.
repo=$(two_commits)
result 0.5 "$(case_of plugins/one/evals/red-then-green 1 1)" | jq 'del(.partial)' >"$repo/canned-result.json"
commit "$repo" "chore: a result that does not say whether it is partial"
compare "$repo" base
check "a result without the field partial: exits 1" equals "$code" 1
check "a result without the field partial: names the field" contains "$err" "compare-evals: the result at head holds a field this program cannot read: KeyError('partial')"

# Nor does a partial result without a reason get a line that names none.
repo=$(two_commits)
result 0.5 "$(case_of plugins/one/evals/red-then-green 1 1)" | jq '.partial = true' >"$repo/canned-result.json"
commit "$repo" "chore: a partial result without a reason"
compare "$repo" base
check "a partial result without a reason: exits 1" equals "$code" 1
check "a partial result without a reason: names the field" contains "$err" "compare-evals: the result at head holds a field this program cannot read: KeyError('partialReason')"

# A run that dies after it named a case file that failed to load, before its
# summary, found a case or not: the line alone does not say.
repo=$(two_commits)
git -C "$repo" rm -q canned-result.json
failed_to_load plugins/two/evals/new-at-head "$invalid_yaml" >"$repo/canned-progress"
commit "$repo" "chore: a head whose run dies"
compare "$repo" base
check "no result at head: exits 1" equals "$code" 1
check "no result at head: says which run and how it ended" contains "$err" "compare-evals: the eval run at head wrote no result (claude exited with status 1)"
check "no result at head: prints what each case scored at the base commit, which was paid for, and what the head run said" equals "$out" "base: $(sha "$repo" base) (base)
head: $(sha "$repo" main)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 25 USD

case                               base
plugins/one/evals/red-then-green   0.00 (1 run)
plugins/one/evals/removed-at-head  1.00 (1 run)
plugins/one/evals/stays-green      1.00 (3 runs)

the eval run at head failed to load plugins/two/evals/new-at-head: $invalid_yaml
the eval run at head wrote no result (claude exited with status 1)

plugins/one/evals/red-then-green at base: grader writes-the-file failed in 1 of 1 runs
plugins/one/evals/red-then-green at base: run 1 of 1 scored 0.00, and its trace is kept at $(kept_root)/base/plugins/one/evals/red-then-green/run-1.jsonl

cost: base 0.25 USD"
check "no result at head: nothing but the traces that the table of the base run names is left behind" \
  nothing_left "$repo" "$out"

repo=$(two_commits)
echo KILL >"$repo/canned-signal"
commit "$repo" "chore: a head whose run a signal ends"
compare "$repo" base
check "a run that a signal ends: exits 1" equals "$code" 1
check "a run that a signal ends: names the signal" contains "$err" "compare-evals: the eval run at head wrote no result (claude was ended by signal SIGKILL)"

# Python names no real-time signal but the first and the last, and the first
# is 34 under glibc.
repo=$(two_commits)
echo 35 >"$repo/canned-signal"
commit "$repo" "chore: a head whose run a real-time signal ends"
compare "$repo" base
check "a run that a signal without a name ends: names it by its number" contains "$err" "compare-evals: the eval run at head wrote no result (claude was ended by signal 35)"

# A head result that the program cannot read is no result either.
repo=$(two_commits)
echo 'Usage: claude plugin eval' >"$repo/canned-result.json"
commit "$repo" "chore: a head whose result is not JSON"
compare "$repo" base
check "an unreadable result at head: exits 1" equals "$code" 1
check "an unreadable result at head: prints the table of the base run, and why there is no other" contains "$out" "
plugins/one/evals/stays-green      1.00 (3 runs)

the result at head is not JSON: "

# When the base run found no case, nothing is left to print, and the error
# names what each run said.
repo=$(two_commits)
rm "$repo/canned-result.json"
failed_to_load plugins/one/evals/stays-green "$invalid_yaml" >"$repo/canned-progress"
no_case_ran >"$repo/canned-stdout"
commit "$repo" "chore: a commit without the case and with a file that fails to load" plugins/one/evals/stays-green
git -C "$repo" tag without-the-case
rm "$repo/canned-stdout"
failed_to_load plugins/two/evals/new-at-head "$invalid_yaml" >"$repo/canned-progress"
commit "$repo" "chore: a head whose run dies" plugins/two/evals/new-at-head
compare "$repo" without-the-case --case 'new-*'
check "no case at base and no result at head: exits 1" equals "$code" 1
check "no case at base and no result at head: prints no table" equals "$out" ""
check "no case at base and no result at head: the error names what each run said, then the case that the start selected at head" equals "$(error_of "$err")" "the eval run at head wrote no result (claude exited with status 1)
the eval run at base failed to load plugins/one/evals/stays-green: $invalid_yaml
the eval run at head failed to load plugins/two/evals/new-at-head: $invalid_yaml
the eval run at head gave no result for plugins/two/evals/new-at-head"

# A base run that writes no result ends the comparison before the head run,
# which would cost money for nothing to compare.
repo=$(two_commits)
git -C "$repo" checkout -q base
git -C "$repo" rm -q canned-result.json
failed_to_load plugins/one/evals/stays-green "$invalid_yaml" >"$repo/canned-progress"
commit "$repo" "chore: a base whose run dies" plugins/one/evals/stays-green
git -C "$repo" tag dead-base
git -C "$repo" checkout -q main
compare "$repo" dead-base
check "no result at base: exits 1" equals "$code" 1
check "no result at base: says which run and how it ended and what it said, then names each case that the start selected, also at head, whose run never started" equals "$(error_of "$err")" "the eval run at base wrote no result (devenv shell exited with status 1)
the eval run at base failed to load plugins/one/evals/stays-green: $invalid_yaml
the eval run at base gave no result for plugins/one/evals/stays-green
$(no_result_at head plugins/one/evals/red-then-green plugins/one/evals/stays-green plugins/two/evals/new-at-head)"
check "no result at base: prints no table" equals "$out" ""
check "no result at base: runs nothing at head" equals "$(call_at head)" ""

# Each run gets the commands of its own commit. The base run enters the
# environment of the base commit with devenv shell, in its checkout; the head
# run keeps the environment that it was started from, the working tree's,
# whose commands lie in the Nix store. The base run finds none of those, so a
# command that the base commit lacks is missing there, as it was then.
mkdir -p "$tmp/store/working-tree-environment/bin"
printf '#!/usr/bin/env bash\necho "check-pull-request of the working tree"\n' \
  >"$tmp/store/working-tree-environment/bin/check-pull-request"
chmod +x "$tmp/store/working-tree-environment/bin/check-pull-request"
path=$tmp/store/working-tree-environment/bin:$with_claude
repo=$(two_commits)
compare "$repo" base
check "a command that the base commit lacks: is not found at base" equals "$(build_at base)" none
check "a command that the base commit lacks: is found at head, in the environment of the working tree" \
  equals "$(build_at head)" "check-pull-request of the working tree"
with_build "$repo" "check-pull-request of the base commit"
cat >"$repo/baseline/claude" <<'EOF'
#!/usr/bin/env bash
printf '%s\tthe claude of an environment\n' "$PWD" >>"$FAKE_CLAUDE_LOG"
exit 1
EOF
chmod +x "$repo/baseline/claude"
commit "$repo" "chore: a commit with an environment of its own"
git -C "$repo" tag with-build
with_build "$repo" "check-pull-request of the head commit"
commit "$repo" "chore: a head that changes the environment"
compare "$repo" with-build
check "a command that both commits have: the base run gets the base commit's build" \
  equals "$(build_at base)" "check-pull-request of the base commit"
check "a command that both commits have: the head run gets the working tree's environment" \
  equals "$(build_at head)" "check-pull-request of the working tree"
check "a claude in the environment of the base commit: both runs start the claude that the program found" \
  lacks "$calls" "the claude of an environment"
check "a command that both commits have: nothing is left behind" nothing_left "$repo" "$out"
path=$with_claude

# Entering the environment of a commit writes git hook shims. Before 7e4605f
# the baseline had them name its configuration by the absolute path of the
# checkout, which compare-evals removes, so a shim in the hooks of the working
# tree would then fail every commit. The base checkout is a repository of its
# own, and the hooks of the working tree stay as they were, whichever form
# the base writes.
for config in '<checkout>/.pre-commit-config.yaml' './.pre-commit-config.yaml'; do
  repo=$(two_commits)
  shim_of "$config" >"$repo/canned-shim"
  commit "$repo" "chore: a commit whose environment writes a shim"
  git -C "$repo" tag writes-a-shim
  rm "$repo/canned-shim"
  commit "$repo" "chore: a head whose environment the shell entered"
  shim_of ./.pre-commit-config.yaml >"$repo/.git/hooks/pre-commit"
  chmod +x "$repo/.git/hooks/pre-commit"
  found=$(hooks "$repo")
  compare "$repo" writes-a-shim
  check "a base whose environment writes a shim naming $config: exits 0" equals "$code" 0
  check "a base whose environment writes a shim naming $config: the hooks of the working tree stay as they were" \
    equals "$(hooks "$repo")" "$found"
done

# An environment that does not build gives no result either. The base run
# starts as devenv shell, which then becomes the harness, so the error names
# devenv shell, whichever of the two ended the run.
repo=$(two_commits)
echo 1 >"$repo/canned-devenv-exit"
commit "$repo" "chore: a commit whose environment does not build"
git -C "$repo" tag broken-environment
rm "$repo/canned-devenv-exit"
commit "$repo" "chore: a head whose environment builds"
compare "$repo" broken-environment
check "an environment that does not build at base: exits 1" equals "$code" 1
check "an environment that does not build at base: says so" \
  contains "$err" "compare-evals: the eval run at base wrote no result (devenv shell exited with status 1)"
check "an environment that does not build at base: runs nothing" equals "$calls" ""

# A terminal sends SIGINT on Ctrl-C and SIGHUP when it closes, and TaskStop of
# Claude Code sends SIGTERM (measured on 2.1.332).
repo=$(two_commits)
: >"$repo/canned-hang"
commit "$repo" "chore: a run that never ends"
for ending in INT:130 TERM:143 HUP:129; do
  name=SIG${ending%:*}
  code=$(signal_when_written "${ending%:*}" "$FAKE_CLAUDE_PID" "$repo" base)
  check "$name: comes while the run is on" test -s "$FAKE_CLAUDE_PID"
  check "$name: comes after the run at the base commit" equals "$(wc -l <"$FAKE_CLAUDE_LOG")" 2
  run_pid=$(<"$FAKE_CLAUDE_PID")
  check "$name: ends the program the way the signal does" equals "$code" "${ending#*:}"
  check "$name: ends the run" gone "$run_pid"
  check "$name: nothing is left behind, not even the trace of the base run below 1.00" nothing_left "$repo"
  kill "$run_pid" 2>/dev/null || true
done

# An interrupt can come while devenv still enters the environment of the base
# commit, and a task of that environment, such as an old baseline's run of its
# git hooks over the checkout, ends with it too.
repo=$(two_commits)
: >"$repo/canned-devenv-hang"
commit "$repo" "chore: an environment whose task never ends"
code=$(signal_when_written INT "$FAKE_TASK_PID" "$repo" main)
check "an interrupt during devenv: comes while a task runs" test -s "$FAKE_TASK_PID"
run_pid=$(<"$FAKE_CLAUDE_PID") task_pid=$(<"$FAKE_TASK_PID")
check "an interrupt during devenv: ends the program the way a signal does" equals "$code" 130
check "an interrupt during devenv: ends devenv" gone "$run_pid"
check "an interrupt during devenv: ends its task" gone "$task_pid"
check "an interrupt during devenv: nothing is left behind" nothing_left "$repo"
kill "$run_pid" "$task_pid" 2>/dev/null || true

repo=$(two_commits)
echo '{"schemaVersion": 2, "suites": []}' >"$repo/canned-result.json"
commit "$repo" "chore: a result of another shape"
compare "$repo" base
check "a result of another shape: exits 1" equals "$code" 1
check "a result of another shape: says what is missing" contains "$err" "compare-evals: the result at head has no list 'cases' (schemaVersion 2)"

repo=$(two_commits)
echo '[]' >"$repo/canned-result.json"
commit "$repo" "chore: a result that is a list"
compare "$repo" base
check "a result that is no object: exits 1" equals "$code" 1
check "a result that is no object: says so" contains "$err" "compare-evals: the result at head is not a JSON object"

repo=$(two_commits)
echo 'Usage: claude plugin eval' >"$repo/canned-result.json"
commit "$repo" "chore: a result that is not JSON"
compare "$repo" base
check "a result that is not JSON: exits 1" equals "$code" 1
check "a result that is not JSON: says so" contains "$err" "compare-evals: the result at head is not JSON"

repo=$(two_commits)
result 0.5 '{"dir": "plugins/one/evals/red-then-green", "arms": {"with": []}}' >"$repo/canned-result.json"
commit "$repo" "chore: a case without a score"
compare "$repo" base
check "a case without a score: exits 1" equals "$code" 1
check "a case without a score: names the field" contains "$err" "compare-evals: the result at head holds a field this program cannot read: KeyError('aggregates')"

repo=$(two_commits)
result 0 >"$repo/canned-result.json"
commit "$repo" "chore: no case at head"
compare "$repo" main --case 'no-such-case'
check "no case at either commit: exits 1" equals "$code" 1
check "no case at either commit: says so" contains "$err" "compare-evals: no eval case ran at base or at head"

repo=$(two_commits)
git -C "$repo" tag -a -m "the first release" release base
compare "$repo" release
check "a base given as an annotated tag: is named by its commit" contains "$out" "base: $(sha "$repo" base) (release)"$'\n'

# Git reads everything after `:/` as the text to search the messages for.
repo=$(two_commits)
compare "$repo" ':/chore: base'
check "a base given as a search of the messages: exits 0" equals "$code" 0
check "a base given as a search of the messages: is named by its commit" contains "$out" "base: $(sha "$repo" base) (:/chore: base)"$'\n'

repo=$(two_commits)
compare "$repo" main:canned-result.json
check "a base that names a file: exits 1" equals "$code" 1
check "a base that names a file: says so" contains "$err" "compare-evals: 'main:canned-result.json' names no commit"
check "a base that names a file: runs nothing" equals "$calls" ""

repo=$(two_commits)
compare "$repo" no-such-branch
check "a base that names no commit: exits 1" equals "$code" 1
check "a base that names no commit: says so" contains "$err" "compare-evals: 'no-such-branch' names no commit"
check "a base that names no commit: runs nothing" equals "$calls" ""
check "a base that names no commit: nothing is left behind" nothing_left "$repo" "$out"

# git gets the base as a revision, never as an option, and the base run gets
# the commit that the base names. Only `git update-ref` makes a branch whose
# name starts with a dash, and only after `--` is such a name the base.
repo=$(two_commits)
git -C "$repo" update-ref refs/heads/--force base
compare "$repo" -- --force
check "a base that starts with a dash: names its commit" contains "$out" "base: $(sha "$repo" base) (--force)"$'\n'
check "a base that starts with a dash: is what the base run checks out" contains "$out" "plugins/one/evals/red-then-green   0.00 (1 run)   1.00 (1 run)"

# The files of the base commit are listed by its hash, never by the name that
# the operator gave, which git could read as an option.
repo=$(two_commits)
result 0.25 "$(case_of plugins/one/evals/red-then-green 0 1)" >"$repo/canned-result.json"
commit "$repo" "chore: a base that has a case without a result" plugins/two/evals/new-at-head
git -C "$repo" update-ref refs/heads/--force HEAD
result 0.5 "$(case_of plugins/two/evals/new-at-head 1 1)" "$(case_of plugins/one/evals/red-then-green 1 1)" >"$repo/canned-result.json"
commit "$repo" "chore: the case gives a result at head"
compare "$repo" -- --force
check "a base that starts with a dash: a case that it has and gave no result for has no dash" contains "$out" "
plugins/two/evals/new-at-head     no result     1.00 (1 run)
"
check "a base that starts with a dash: the start fails for that case" \
  equals "$code $(error_of "$err")" "1 the eval run at base gave no result for plugins/two/evals/new-at-head"

# A start is held to the cases that it selected: a case below
# plugins/<plugin>/evals/ that the commit of a run has, that --plugin and
# --case do not leave out, and that the run gave no result for fails the
# start, by name. The program learns the cases from the files of the commit
# and reads no word of the harness for it. The stub applies neither option,
# so every start of one fixture commit gets the same result, and only the
# selection of the program differs.
repo=$(four_cases)
short=$(git -C "$repo" rev-parse --short main)
compare "$repo" --at main
check "a selected case without a result: exits 1" equals "$code" 1
check "a selected case without a result: has a row that says so, and a line that names it below what the harness said, and neither a prompt.md inside a case nor one below the evals/ of a skill is a case" equals "$out" "at: $(sha "$repo" main) (main)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 25 USD

case                                                $short
plugins/other/evals/says-delta                      1.00 (1 run)
plugins/scratch/evals/says-alpha                    1.00 (1 run)
plugins/scratch/evals/says-beta                     1.00 (1 run)
plugins/scratch/evals/says-gamma-with-three-dashes  no result

the eval run at $short failed to load $three_dashes: $unexpected_eof
the eval run at $short gave no result for plugins/scratch/evals/says-gamma-with-three-dashes

cost: $short 0.25 USD"
check "a selected case without a result: the error is the line that names it" \
  equals "$(error_of "$err")" "the eval run at $short gave no result for plugins/scratch/evals/says-gamma-with-three-dashes"

for selection in "--plugin scratch" "--case says-gamm?-with-three-dashes" "--case *three-dashes" \
  "--plugin scratch --case says-gamma*"; do
  read -r -a words <<<"$selection"
  compare "$repo" --at main "${words[@]}"
  check "a start with $selection selects the case without a result: exits 1 and names it" \
    equals "$code $(error_of "$err")" "1 the eval run at $short gave no result for $three_dashes"
done
check "a start with --plugin scratch --case says-gamma*: a result for a case outside the selection keeps its row" \
  contains "$out" "
plugins/other/evals/says-delta                      1.00 (1 run)
plugins/scratch/evals/says-alpha                    1.00 (1 run)
"
for selection in "--plugin other" "--case says-alpha" "--case gamma" "--case says-gamma" \
  "--case says-gamma.with-three-dashes" "--case says-[g]amma-with-three-dashes" \
  "--case SAYS-GAMMA-WITH-THREE-DASHES" "--plugin other --case says-gamma*"; do
  read -r -a words <<<"$selection"
  compare "$repo" --at main "${words[@]}"
  check "a start with $selection does not select the case without a result: exits 0, with the line of the harness about that case as its only word on it" equals "$code $out" "0 at: $(sha "$repo" main) (main)
claude: 2.1.325 (Claude Code)
granted tools: none
ceiling: 25 USD

case                              $short
plugins/other/evals/says-delta    1.00 (1 run)
plugins/scratch/evals/says-alpha  1.00 (1 run)
plugins/scratch/evals/says-beta   1.00 (1 run)

the eval run at $short failed to load $three_dashes: $unexpected_eof

cost: $short 0.25 USD"
done

compare "$repo" loads
check "a selected case without a result at head: exits 1 and names it" \
  equals "$code $(error_of "$err")" "1 the eval run at head gave no result for $three_dashes"
check "a selected case without a result at head: the score of the base run stays beside no result" contains "$out" "
case                                                base          head
plugins/other/evals/says-delta                      1.00 (1 run)  1.00 (1 run)
plugins/scratch/evals/says-alpha                    1.00 (1 run)  1.00 (1 run)
plugins/scratch/evals/says-beta                     1.00 (1 run)  1.00 (1 run)
plugins/scratch/evals/says-gamma-with-three-dashes  1.00 (1 run)  no result

the eval run at head failed to load $three_dashes: $unexpected_eof
the eval run at head gave no result for $three_dashes

cost: base 0.40 USD, head 0.25 USD"

compare "$repo" main
check "a selected case without a result at both commits: exits 1 and names it at each, the base first" \
  equals "$code $(error_of "$err")" "1 the eval run at base gave no result for $three_dashes
the eval run at head gave no result for $three_dashes"
check "a selected case without a result at both commits: has a row, and each run has its lines, the base first" contains "$out" "
plugins/scratch/evals/says-gamma-with-three-dashes  no result     no result

the eval run at base failed to load $three_dashes: $unexpected_eof
the eval run at base gave no result for $three_dashes
the eval run at head failed to load $three_dashes: $unexpected_eof
the eval run at head gave no result for $three_dashes

cost: base 0.25 USD, head 0.25 USD"

result 0.5 "$says_alpha" "$says_beta" "$says_gamma" "$says_delta" >"$repo/canned-result.json"
rm "$repo/canned-progress" "$repo/canned-exit"
git -C "$repo" add -A
git -C "$repo" commit -q -m "chore: the grader loads again"
compare "$repo" fails-to-load
check "a selected case without a result at base: the head run still runs, and the start exits 1 and names the case" \
  equals "$(wc -l <<<"$calls") $code $(error_of "$err")" "2 1 the eval run at base gave no result for $three_dashes"
check "a selected case without a result at base: the score of the head run stays beside no result" contains "$out" "
plugins/scratch/evals/says-gamma-with-three-dashes  no result     1.00 (1 run)

the eval run at base failed to load $three_dashes: $unexpected_eof
the eval run at base gave no result for $three_dashes

cost: base 0.25 USD, head 0.50 USD"

# The harness need not say anything about a case that it gives no result for.
result 0.5 "$says_alpha" "$says_gamma" "$says_delta" >"$repo/canned-result.json"
compare "$repo" loads
check "a selected case without a result and without a word of the harness: exits 1 and names it" \
  equals "$code $(error_of "$err")" "1 the eval run at head gave no result for plugins/scratch/evals/says-beta"
check "a selected case without a result and without a word of the harness: the line of the program is the only one" contains "$out" "
plugins/scratch/evals/says-beta                     1.00 (1 run)  no result
plugins/scratch/evals/says-gamma-with-three-dashes  1.00 (1 run)  1.00 (1 run)

the eval run at head gave no result for plugins/scratch/evals/says-beta

cost: base 0.40 USD, head 0.50 USD"
git -C "$repo" checkout -q canned-result.json

# A run without a result at all gave none for any case that the start
# selected at its commit, whether it wrote no result, did not start for the
# ceiling, or never started because the run before it stopped the start.
every_case=(plugins/other/evals/says-delta plugins/scratch/evals/says-alpha plugins/scratch/evals/says-beta
  "$three_dashes")
compare "$repo" loads --max-cost-usd 0.4
did_not_start="the eval run at head did not start: the eval run at base cost 0.40 USD, and the ceiling of this start is 0.4 USD
a run of a case cost 0.10 USD on average at base (4 runs of 4 cases), and a start under a higher ceiling pays for every case again
$(no_result_at head "${every_case[@]}")"
check "a head run that did not start: exits 1, and the error gives the reason first and then each case that the start selected at head" \
  equals "$code $(error_of "$err")" "1 $did_not_start"
check "a head run that did not start: the same lines follow the table of the base run" contains "$out" "
plugins/scratch/evals/says-gamma-with-three-dashes  1.00 (1 run)

$did_not_start

cost: base 0.40 USD"

git -C "$repo" rm -q canned-result.json
git -C "$repo" commit -q -m "chore: a run that dies"
short=$(git -C "$repo" rev-parse --short main)
compare "$repo" loads
wrote_no_result="the eval run at head wrote no result (claude exited with status 1)
$(no_result_at head "${every_case[@]}")"
check "a head run that wrote no result: exits 1, and the error gives the reason first and then each case that the start selected at head" \
  equals "$code $(error_of "$err")" "1 $wrote_no_result"
check "a head run that wrote no result: the same lines follow the table of the base run" contains "$out" "
plugins/scratch/evals/says-gamma-with-three-dashes  1.00 (1 run)

$wrote_no_result

cost: base 0.40 USD"
compare "$repo" main
check "a base run that wrote no result: exits 1 without a table and without a head run" \
  equals "$code $out $(call_at head)" "1  "
check "a base run that wrote no result: the error names each case that the start selected at base and at head, whose run never started" \
  equals "$(error_of "$err")" "the eval run at base wrote no result (devenv shell exited with status 1)
$(no_result_at base "${every_case[@]}")
$(no_result_at head "${every_case[@]}")"
compare "$repo" --at main --plugin other
check "one commit whose run wrote no result: exits 1, and the error names each case that the start selected" \
  equals "$code $(error_of "$err")" "1 the eval run at $short wrote no result (devenv shell exited with status 1)
the eval run at $short gave no result for plugins/other/evals/says-delta"

# To the shell of a run, a checkout holds the plugins that the case loads and
# nothing else, so a link that leads out of them is dead there (issue 349,
# measured in one run on Claude Code 2.1.347). The checkout of a run therefore
# holds a copy of its file in place of each link of the commit that leads to
# a regular file, and no run gets a grant to read through a link.
repo=$(shared_by_link)
skill=plugins/one/skills/review
checklist="$skill/CHECKLIST.md: a file: The checklist that the skill links."
directory="$skill/references: a symbolic link to ../../../../shared/references"
compare "$repo" before-the-tool
check "links to shared files: exits 0" equals "$code" 0
check "links to shared files: the base checkout holds a copy of the document, and the link whose file the commit lacks and the link to a directory as they are" equals "$(held_at base)" "$checklist
$skill/check-skill: a symbolic link to ../../../../shared/check-skill
$directory"
check "links to shared files: the head checkout holds a copy of the document and of the tool, executable as the tool is, and the link to a directory as it is" equals "$(held_at head)" "$checklist
$skill/check-skill: an executable file: echo The skill passes.
$directory"
check "links to shared files: neither run gets a list of tools, which would grant what the operator did not name" \
  lacks "$calls" "--allow-tools"
check "links to shared files: the working tree keeps its links" \
  equals "$(readlink "$repo/$skill/CHECKLIST.md" "$repo/$skill/check-skill" "$repo/$skill/references")" "../../../../shared/CHECKLIST.md
../../../../shared/check-skill
../../../../shared/references"
check "links to shared files: the working tree is as it was, and nothing is left behind" nothing_left "$repo" "$out"
compare "$repo" --at before-the-tool
check "links to shared files in a start of one commit: the checkout holds a copy of the document too" \
  equals "$code $(held_at base)" "0 $checklist
$skill/check-skill: a symbolic link to ../../../../shared/check-skill
$directory"

repo=$(two_commits)
compare "$repo"
check "no base: is a usage error" equals "$code" 2
check "no base: runs nothing" equals "$calls" ""
check "no base: says that a start names a base or one commit" \
  contains "$err" "compare-evals: error: one of the arguments base --at is required"
compare "$repo" main~1 --at main
check "a base and one commit: is a usage error that runs nothing" equals "$code $calls" "2 "
check "a base and one commit: says so" contains "$err" "compare-evals: error: argument --at: not allowed with argument base"

# The list of tools takes every word after it, the base included.
repo=$(two_commits)
compare "$repo" --allow-tools Write main~1
check "a base after the list of tools: is a usage error" equals "$code" 2
check "a base after the list of tools: the usage line puts the base first" \
  contains "$err" "usage: compare-evals (base | --at COMMIT) [-h] [--plugin NAME] [--case GLOB] [--runs N] [--model MODEL] [--max-cost-usd USD] [--allow-tools TOOL [TOOL ...]]"
check "a base after the list of tools: runs nothing" equals "$calls" ""

# Only the options of the usage line reach the harness, so none can move the
# result that the program reads or publish the report.
repo=$(two_commits)
for option in --output-dir --json --report --publish-report; do
  compare "$repo" main~1 "$option" "$tmp/elsewhere"
  check "an option of the harness, $option: is a usage error" equals "$code" 2
  check "an option of the harness, $option: runs nothing" equals "$calls" ""
done

# A value reaches the harness as a word of its own, and one that starts with a
# dash could be an option to it. No case, model or tool starts with one.
repo=$(two_commits)
for argument in --case=--publish-report --allow-tools=--publish-report --model=--output-dir=/elsewhere; do
  compare "$repo" main~1 "$argument"
  check "a value that starts with a dash, $argument: is a usage error" equals "$code" 2
  check "a value that starts with a dash, $argument: says so" \
    contains "$err" "compare-evals: error: argument ${argument%%=*}: a value cannot start with a dash: '${argument#*=}'"
  check "a value that starts with a dash, $argument: runs nothing" equals "$calls" ""
done

# argparse refuses most such values after a space, and takes one that looks
# like a negative number.
compare "$repo" main~1 --case -1
check "a negative number after a space: is a usage error" equals "$code" 2
check "a negative number after a space: runs nothing" equals "$calls" ""

# Nor does the harness get a value that names nothing: an empty one, which is
# what --model=$MODEL gives where the variable is not set, or one that opens
# or ends with white space. No case, model or tool has such a name.
for argument in --case= --model= --allow-tools=; do
  compare "$repo" main~1 "$argument"
  check "an empty value, $argument: is a usage error" equals "$code" 2
  check "an empty value, $argument: says so" \
    contains "$err" "compare-evals: error: argument ${argument%=}: a value cannot be empty"
  check "an empty value, $argument: runs nothing" equals "$calls" ""
done
for argument in "--case= --publish-report" "--model=sonnet " "--allow-tools= Write"; do
  compare "$repo" main~1 "$argument"
  check "a value with white space at an end, $argument: is a usage error" equals "$code" 2
  check "a value with white space at an end, $argument: says so" \
    contains "$err" "compare-evals: error: argument ${argument%%=*}: a value cannot open or end with white space: '${argument#*=}'"
  check "a value with white space at an end, $argument: runs nothing" equals "$calls" ""
done
compare "$repo" main~1 $'--case=\tred-then-green'
check "a value with a tab at an end: is a usage error" equals "$code" 2
check "a value with a tab at an end: says so, and shows the tab" \
  contains "$err" "compare-evals: error: argument --case: a value cannot open or end with white space: '\\tred-then-green'"
check "a value with a tab at an end: runs nothing" equals "$calls" ""

# No comparison has fewer than 1 run. The harness gets a number of runs as
# digits, without the white space that may stand in front of them on the
# command line.
for runs in 0 -1 ' -1'; do
  compare "$repo" main~1 "--runs=$runs"
  check "a number of runs below 1, '$runs': is a usage error" equals "$code" 2
  check "a number of runs below 1, '$runs': says so" \
    contains "$err" "compare-evals: error: argument --runs: a number of runs must be 1 or more: '$runs'"
  check "a number of runs below 1, '$runs': runs nothing" equals "$calls" ""
done
compare "$repo" main~1 --runs 0
check "a number of runs below 1 after a space: is a usage error" equals "$code" 2
check "a number of runs below 1 after a space: runs nothing" equals "$calls" ""
compare "$repo" main~1 --runs ' 3'
check "a number of runs after white space: reaches the harness as digits" contains "$calls" "--scaffold --runs 3 --"

for usd in 0 -1 inf nan; do
  compare "$repo" main~1 "--max-cost-usd=$usd"
  check "a ceiling of $usd: is a usage error" equals "$code" 2
  check "a ceiling of $usd: says so" \
    contains "$err" "compare-evals: error: argument --max-cost-usd: a ceiling must be a number above 0: '$usd'"
  check "a ceiling of $usd: runs nothing" equals "$calls" ""
done
compare "$repo" main~1 --max-cost-usd abc
check "a ceiling that is no number: is a usage error" equals "$code" 2
check "a ceiling that is no number: runs nothing" equals "$calls" ""

ANTHROPIC_API_KEY=a-key-of-the-fixture compare "$repo" main~1
check "a key and no ceiling: is a usage error" equals "$code" 2
check "a key and no ceiling: runs nothing" equals "$calls" ""
check "a key and no ceiling: says why, and what to name" contains "$err" "
compare-evals: error: ANTHROPIC_API_KEY is set, and such a key pays for every run in place of the subscription login without the run saying so. The default ceiling of 25 USD does not count then, so name the ceiling of this start with --max-cost-usd"
ANTHROPIC_API_KEY=a-key-of-the-fixture compare "$repo" main~1 --max-cost-usd 25
check "a key and a named ceiling: the comparison runs at both commits" \
  equals "$code $(wc -l <<<"$calls")" "0 2"
# The empty string is no key: a run under it used the login (measured on
# Claude Code 2.1.332).
ANTHROPIC_API_KEY="" compare "$repo" main~1
check "an empty key and no ceiling: the comparison runs at both commits" \
  equals "$code $(wc -l <<<"$calls")" "0 2"

path=$without_claude
repo=$(two_commits)
compare "$repo" main~1
check "claude is not on the PATH: exits 1" equals "$code" 1
check "claude is not on the PATH: says so" contains "$err" "compare-evals: claude is not on the PATH"
check "claude is not on the PATH: nothing is left behind" nothing_left "$repo" "$out"
path=$without_devenv
compare "$repo" main~1
check "devenv is not on the PATH: exits 1" equals "$code" 1
check "devenv is not on the PATH: says so" contains "$err" "compare-evals: devenv is not on the PATH"
check "devenv is not on the PATH: runs nothing" equals "$calls" ""
path=$with_claude

mkdir "$tmp/profile" "$tmp/switched"
ln -s "$tmp/bin/claude" "$tmp/profile/claude"
cat >"$tmp/switched/claude" <<'EOF'
#!/usr/bin/env bash
if [[ $* == --version ]]; then
  echo "2.1.322 (Claude Code)"
  exit 0
fi
printf '%s\tthe claude of the switched profile\n' "$PWD" >>"$FAKE_CLAUDE_LOG"
exit 1
EOF
chmod +x "$tmp/switched/claude"
path=$tmp/profile:$tmp/devenv:$tmp/tools
repo=$(two_commits)
export FAKE_PROFILE_LINK=$tmp/profile/claude FAKE_PROFILE_UPDATE=$tmp/switched/claude
compare "$repo" main~1
unset FAKE_PROFILE_LINK FAKE_PROFILE_UPDATE
check "a profile switched while the suite runs: the link leads to the other harness afterwards" \
  equals "$(readlink "$tmp/profile/claude")" "$tmp/switched/claude"
check "a profile switched while the suite runs: exits 0" equals "$code" 0
check "a profile switched while the suite runs: neither run starts the other harness" \
  lacks "$calls" "the claude of the switched profile"
check "a profile switched while the suite runs: the header names the version of the harness that both runs started" \
  contains "$out" $'\nclaude: 2.1.325 (Claude Code)\n'
path=$with_claude

mkdir "$tmp/failing" "$tmp/silent" "$tmp/killed"
cat >"$tmp/failing/claude" <<EOF
#!/usr/bin/env bash
[[ \$* != --version ]] || exec "$tmp/failing/node" "\$@"
exec "$tmp/bin/claude" "\$@"
EOF
cat >"$tmp/silent/claude" <<EOF
#!/usr/bin/env bash
[[ \$* != --version ]] || exit 0
exec "$tmp/bin/claude" "\$@"
EOF
cat >"$tmp/killed/claude" <<EOF
#!/usr/bin/env bash
[[ \$* != --version ]] || kill -s KILL "\$\$"
exec "$tmp/bin/claude" "\$@"
EOF
chmod +x "$tmp/failing/claude" "$tmp/silent/claude" "$tmp/killed/claude"
failing=$(cd "$tmp/failing" && pwd -P)/claude
path=$tmp/failing:$with_claude
compare "$repo" main~1
check "a harness whose --version fails: exits 1 before any run" equals "$code $calls" "1 "
check "a harness whose --version fails: prints no table" equals "$out" ""
check "a harness whose --version fails: says so, with what it said" equals "$err" \
  "compare-evals: cannot read the version of Claude Code from $failing: --version exited with status 127: $failing: line 2: $tmp/failing/node: No such file or directory"
path=$tmp/silent:$with_claude
compare "$repo" main~1
check "a harness that prints no version: exits 1 before any run" equals "$code $calls" "1 "
check "a harness that prints no version: says so" equals "$err" \
  "compare-evals: cannot read the version of Claude Code from $(cd "$tmp/silent" && pwd -P)/claude: --version printed nothing"
path=$tmp/killed:$with_claude
compare "$repo" main~1
check "a harness whose --version a signal ends: exits 1 before any run" equals "$code $calls" "1 "
check "a harness whose --version a signal ends: names the signal" equals "$err" \
  "compare-evals: cannot read the version of Claude Code from $(cd "$tmp/killed" && pwd -P)/claude: --version was ended by signal SIGKILL"
path=$with_claude

shell_root=$tmp/empty
compare "$repo" main~1
check "the devenv shell of another directory: exits 1" equals "$code" 1
check "the devenv shell of another directory: says so" contains "$err" \
  "compare-evals: start compare-evals from the devenv shell of the working tree $repo, not from the devenv shell of $tmp/empty"
check "the devenv shell of another directory: runs nothing" equals "$calls" ""
shell_root=""

compare "$tmp/empty" main
check "outside a repository: exits 1" equals "$code" 1
check "outside a repository: says so" contains "$err" "compare-evals: not inside a git repository"

if ((failures > 0)); then
  echo "test-compare-evals: $failures failure(s)" >&2
  exit 1
fi
echo "test-compare-evals: ok"

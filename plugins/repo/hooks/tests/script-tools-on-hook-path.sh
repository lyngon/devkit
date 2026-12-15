#!/usr/bin/env bash
set -euo pipefail

if (($# != 1)); then
  echo "usage: script-tools-on-hook-path.sh <the PATH that holds the script tools>" >&2
  exit 2
fi
script_tools=$1
plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
tmp=$(cd "$tmp" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
failures=0

bash_alone=$tmp/bash-alone
mkdir -p "$bash_alone"
ln -s "$(command -v bash)" "$bash_alone/bash"
IFS=: read -ra script_tool_dirs <<<"$script_tools"

script_tools_without() {
  local path=$bash_alone dir program holds_one
  for dir in "${script_tool_dirs[@]}"; do
    holds_one=""
    for program in "$@"; do
      [[ ! -x $dir/$program ]] || holds_one=yes
    done
    [[ -n $holds_one ]] || path+=:$dir
  done
  echo "$path"
}

tree=$tmp/repository
mkdir -p "$tree/.git" "$tree/apps/demo"
touch "$tree/devenv.nix"
plain=$tmp/plain
mkdir -p "$plain/.git"

command=$(jq -r '.hooks.SessionStart[].hooks[].command | select(contains("/hooks/script-tools-on-hook-path.sh"))' "$plugin_root/hooks/hooks.json")

run_hook() {
  code=0
  out=$(cd "$2" && env -i PATH="$1" HOME="$tmp" CLAUDE_PLUGIN_ROOT="$plugin_root" CLAUDE_PROJECT_DIR="$2" \
    "$bash_alone/bash" -c "${command:-exit 99}" 2>"$tmp/stderr" <<<'{"hook_event_name":"SessionStart","source":"startup"}') || code=$?
  err=$(<"$tmp/stderr")
}

operator_message() {
  jq -r .systemMessage <<<"$out"
}

model_context() {
  jq -r '.hookSpecificOutput | "\(.hookEventName): \(.additionalContext)"' <<<"$out"
}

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
    echo "  expected: $2"
    echo "  actual:   $1"
    return 1
  }
}

names_a_program_of() {
  local named
  named=$(operator_message)
  named=${named%% *}
  [[ -n $named && -x $1/$named ]] || {
    echo "  the hook named: ${named:-nothing}"
    return 1
  }
}

no_python_hook_runs="No Python hook of a plugin runs, and Claude Code goes on as if it did not exist, the build plugin's guard on OpenTofu commands that write included."
how_to_start="A session started from a shell where the repository's devenv environment is loaded runs them. In VS Code, close the window and open the repository with code . from such a shell, because the Claude Code extension keeps the first PATH it reads in a window."
session_start_does_less="Without git, the repo plugin's session-start hook does not fetch origin, does not say when a branch is behind or its upstream is gone, does not make git ignore .claude/worktrees/, and deletes no local branch whose changes are already in the default branch of origin."
without_cat="Without cat, the repo plugin's session-start hook does nothing, its hook that exports the devenv environment sets up neither that environment nor an agent identity for Bash commands, and the conventions plugin's hook does not tell the session to invoke the conventions skills."
without_grep="Without grep, the repo plugin's session-start hook does not tell the session that the repository follows the Lyngon structure, and its hook that exports the devenv environment does not export it through direnv where direnv has allowed .envrc."
without_find="Without find, the repo plugin's hook that exports the devenv environment sets up neither that environment nor an agent identity for Bash commands, and after a resume its session-start hook does not say at the first prompt when a branch is behind or that the repository follows the Lyngon structure."
without_sed="Without sed, the repo plugin's hook that exports the devenv environment does not tell the session when a devenv evaluation fails in a working tree that it evaluated before, and does not wait for a devenv file to change before it evaluates there again."
missing_all="python3, shfmt, pygmentize, git, cat, grep, find and sed are missing from the PATH that Claude Code gives its hooks. That is the PATH the session started with, which lacks the repository's devenv environment, and the environment that Bash commands get never reaches a hook. $no_python_hook_runs $session_start_does_less $without_cat $without_grep $without_find $without_sed"

run_hook "$bash_alone:$script_tools" "$tree"
check "the baseline's script tools on the PATH: nothing" equals "$code|$out|$err" "0||"

run_hook "$bash_alone" "$tree"
check "no tool on the PATH: the operator reads which, what that turns off and how to start a session that runs them" \
  equals "$code|$(operator_message)|$err" "0|$missing_all $how_to_start|"
check "no tool on the PATH: the model reads the same and is told to pass it on" \
  equals "$(model_context)" "SessionStart: $missing_all Tell the operator in your first reply. $how_to_start"

run_hook "$(script_tools_without python3)" "$tree"
check "python3 missing, the others there: python3 alone is named" \
  equals "$(operator_message)" "python3 is missing from the PATH that Claude Code gives its hooks. That is the PATH the session started with, which lacks the repository's devenv environment, and the environment that Bash commands get never reaches a hook. $no_python_hook_runs $how_to_start"

run_hook "$(script_tools_without shfmt)" "$tree"
check "shfmt missing, the others there: shfmt is named, with what a hook that parses shell does without it" \
  equals "$(operator_message)" "shfmt is missing from the PATH that Claude Code gives its hooks. That is the PATH the session started with, which lacks the repository's devenv environment, and the environment that Bash commands get never reaches a hook. No hook can parse a shell command without shfmt, so the build plugin's guard on OpenTofu commands refuses each one that names tofu. $how_to_start"

run_hook "$(script_tools_without pygmentize)" "$tree"
check "pygmentize missing, the others there: pygmentize is named, with what the comment auditor's guard does without it" \
  equals "$(operator_message)" "pygmentize is missing from the PATH that Claude Code gives its hooks. That is the PATH the session started with, which lacks the repository's devenv environment, and the environment that Bash commands get never reaches a hook. No hook can tell comments from code without pygmentize, so the build plugin's guard on the comment auditor refuses each edit it makes inside a repository. $how_to_start"

run_hook "$(script_tools_without git)" "$tree"
check "git missing, the others there: git is named, with what the session-start hook and the hook on the status marker do without it" \
  equals "$(operator_message)" "git is missing from the PATH that Claude Code gives its hooks. That is the PATH the session started with, which lacks the repository's devenv environment, and the environment that Bash commands get never reaches a hook. $session_start_does_less The build plugin's hook on the status marker cannot show without git that the checkout holds nothing that origin lacks, so it sends back each message that ends with Session complete. $how_to_start"

run_hook "$(script_tools_without shfmt pygmentize)" "$tree"
check "shfmt and pygmentize missing, the others there: both are named, with what each turns off" \
  equals "$(operator_message)" "shfmt and pygmentize are missing from the PATH that Claude Code gives its hooks. That is the PATH the session started with, which lacks the repository's devenv environment, and the environment that Bash commands get never reaches a hook. No hook can parse a shell command without shfmt, so the build plugin's guard on OpenTofu commands refuses each one that names tofu. No hook can tell comments from code without pygmentize, so the build plugin's guard on the comment auditor refuses each edit it makes inside a repository. $how_to_start"

run_hook "$bash_alone" "$tree/apps/demo"
check "started in a directory of the repository: the same message" \
  equals "$(operator_message)" "$missing_all $how_to_start"

run_hook "$bash_alone" "$plain"
check "a repository without a devenv.nix, which no devenv shell can fix: nothing" equals "$code|$out|$err" "0||"

for left_out in "${script_tool_dirs[@]}"; do
  rest=$bash_alone
  for dir in "${script_tool_dirs[@]}"; do
    [[ $dir == "$left_out" ]] || rest+=:$dir
  done
  run_hook "$rest" "$tree"
  check "the baseline's script tools without $left_out: the hook names a program of that directory" names_a_program_of "$left_out"
done

if ((failures > 0)); then
  echo "script-tools-on-hook-path tests: $failures failure(s)" >&2
  exit 1
fi
echo "script-tools-on-hook-path tests: ok"

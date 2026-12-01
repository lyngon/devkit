#!/usr/bin/env bash
# Exercise the devkit plugin's hook script: what it writes to the environment
# file in an eval run and outside one. zsh and bash read the file back, as
# Claude Code's Bash tool does before a command. Run through `devenv test`.
set -euo pipefail

hooks=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

# --- Fixture helpers ---------------------------------------------------------

tools=$tmp/tools
mkdir -p "$tools" "$tmp/with space" "$tmp/it's"
ln -s "$(command -v bash)" "$tools/bash"
ln -s "$(command -v cat)" "$tools/cat"
ln -s "$(command -v git)" "$tools/git"
ln -s "$(command -v mkdir)" "$tools/mkdir"
session_path="$tmp/with space:$tmp/it's:$tools"

fresh='{"session_id":"fresh-session","transcript_path":"/projects/fresh-session.jsonl","cwd":"/cwd","hook_event_name":"SessionStart","source":"startup"}'
resumed='{"session_id":"recorded-session","transcript_path":"/projects/recorded-session.jsonl","cwd":"/cwd","hook_event_name":"SessionStart","source":"resume"}'
sessions=$tmp/config/session-env

run_hook() {
  local input=$1
  shift
  code=0
  rm -f "$tmp/env-file.sh"
  out=$(env -i PATH="$session_path" HOME="$tmp" _=/usr/bin/env "$@" \
    "$hooks/export-environment-to-eval-run.sh" <<<"$input" 2>"$tmp/stderr") || code=$?
  err=$(<"$tmp/stderr")
}

session_env_file() {
  local session=$1
  rm -rf "$sessions"
  mkdir -p "$sessions/$session"
  printf '%s' "$sessions/$session/sessionstart-hook-2.sh"
}

after_env_file() {
  local shell=$1 variable=$2 file=${3:-$tmp/env-file.sh}
  env -i PATH=/replaced/by/the/shell "$(command -v "$shell")" -c "source '$file' && printf %s \"\${$variable-unset}\""
}

# The sandbox of a run puts a character device at each of these paths of the
# working directory (measured on Claude Code 2.1.332). A file that nobody may
# read stands in for a device here: git lists either as untracked and fails to
# add it.
devices_of_a_run=(
  .bash_profile .bashrc .eval-artifacts .gitconfig .gitmodules .idea .mcp.json .profile .ripgreprc .vscode
  .zprofile .zshrc .claude/agents .claude/commands .claude/hooks .claude/launch.json .claude/loop.md
  .claude/output-styles .claude/routines .claude/scheduled_tasks.json .claude/settings.json
  .claude/settings.local.json .claude/skills .claude/workflows
)

a_repository_as_a_run_finds_it() {
  local device
  repository=$(mktemp -d "$tmp/repository.XXXXXX")
  git -C "$repository" init -q -b main
  printf '# Orders\n' >"$repository/README.md"
  git -C "$repository" add -A
  git -C "$repository" -c user.name=seed -c user.email=seed@example.com commit -q -m "chore: seed the repository"
  mkdir "$repository/.claude"
  for device in "${devices_of_a_run[@]}"; do
    : >"$repository/$device"
    chmod 000 "$repository/$device"
  done
  echo new >"$repository/new.txt"
}

staging_after_env_file() {
  local shell=$1
  shift
  env -i PATH=/replaced/by/the/shell HOME="$tmp" GIT_CONFIG_NOSYSTEM=1 "$@" "$(command -v "$shell")" -c \
    "source '$tmp/env-file.sh' && cd '$repository' && { git add -A 2>/dev/null; echo \"git add -A: \$?\"; git status --short; git config user.name || true; }"
}

last_line_of_staging_without_the_env_file() {
  local said
  said=$(env -i PATH="$tools" HOME="$tmp" GIT_CONFIG_NOSYSTEM=1 git -C "$repository" add -A 2>&1) || true
  printf '%s' "${said##*$'\n'}"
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
    echo "  expected: $2"
    echo "  actual:   $1"
    return 1
  }
}

# --- export-environment-to-eval-run.sh ---------------------------------------

run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$tmp/env-file.sh"
check "eval run: a command in zsh gets the PATH of the session" \
  equals "$(after_env_file zsh PATH)" "$session_path"
check "eval run: a command in bash gets the PATH of the session" \
  equals "$(after_env_file bash PATH)" "$session_path"
check "eval run: exits 0, adds nothing to the context and says what it did" \
  equals "$code|$out|$err" "0||devkit plugin: exported the PATH of the session to the shell commands of this eval run"

run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$tmp/env-file.sh" \
  EVAL_EXPORT_LIMIT_IN_DAYS="it's 365 days" EVAL_OTHER=kept-back
check "eval run: a variable named EVAL_EXPORT_<NAME> reaches a command in zsh as <NAME>" \
  equals "$(after_env_file zsh LIMIT_IN_DAYS)" "it's 365 days"
check "eval run: a variable named EVAL_EXPORT_<NAME> reaches a command in bash as <NAME>" \
  equals "$(after_env_file bash LIMIT_IN_DAYS)" "it's 365 days"
check "eval run: a variable of another name reaches no command" \
  equals "$(after_env_file zsh OTHER)" "unset"
check "eval run: the PATH of the session is exported beside the variable" \
  equals "$(after_env_file zsh PATH)" "$session_path"

run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$tmp/env-file.sh" EVAL_EXPORT_1ST=one EVAL_EXPORT_SECOND=two
check "eval run: a name that no shell can export is left out, and the others arrive" \
  equals "$(after_env_file zsh SECOND)" "two"
check "eval run: the name that was left out is on stderr" \
  equals "$code|$out|$err" "0||devkit plugin: left out EVAL_EXPORT_1ST, because 1ST is no name of a variable
devkit plugin: exported the PATH of the session to the shell commands of this eval run"

run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$tmp/env-file.sh" \
  CLAUDE_PROJECT_DIR="$tmp/with space" EVAL_PREPEND_TO_PATH=".git/forge/bin"
check "eval run: EVAL_PREPEND_TO_PATH puts that directory of the project in front of the PATH, in zsh" \
  equals "$(after_env_file zsh PATH)" "$tmp/with space/.git/forge/bin:$session_path"
check "eval run: EVAL_PREPEND_TO_PATH puts that directory of the project in front of the PATH, in bash" \
  equals "$(after_env_file bash PATH)" "$tmp/with space/.git/forge/bin:$session_path"

(cd "$tmp/it's" && run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$tmp/env-file.sh" EVAL_PREPEND_TO_PATH=bin)
check "eval run: without CLAUDE_PROJECT_DIR, EVAL_PREPEND_TO_PATH is a directory of the working directory" \
  equals "$(after_env_file zsh PATH)" "$tmp/it's/bin:$session_path"

for outside in "/usr/local/bin" "../bin" "bin/../../bin"; do
  run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$tmp/env-file.sh" \
    CLAUDE_PROJECT_DIR="$tmp/with space" EVAL_PREPEND_TO_PATH="$outside"
  check "eval run: EVAL_PREPEND_TO_PATH=$outside leaves the PATH of the session as it is" \
    equals "$(after_env_file zsh PATH)" "$session_path"
  check "eval run: EVAL_PREPEND_TO_PATH=$outside is named on stderr" \
    equals "$code|$out|$err" "0||devkit plugin: left out EVAL_PREPEND_TO_PATH, because $outside is no directory inside the project
devkit plugin: exported the PATH of the session to the shell commands of this eval run"
done

run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$(session_env_file fresh-session)"
check "eval run: a command in zsh that runs the files of its session gets the PATH of the session" \
  equals "$(after_env_file zsh PATH "$sessions/fresh-session/sessionstart-hook-2.sh")" "$session_path"

run_hook "$resumed" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$(session_env_file new-session)" \
  CLAUDE_PROJECT_DIR="$tmp/with space" EVAL_PREPEND_TO_PATH=".git/forge/bin"
check "resumed eval run: a command in zsh that runs the files of the resumed session gets the PATH of the session" \
  equals "$(after_env_file zsh PATH "$sessions/recorded-session/sessionstart-hook-2.sh")" "$tmp/with space/.git/forge/bin:$session_path"
check "resumed eval run: a command in bash that runs the files of the resumed session gets the PATH of the session" \
  equals "$(after_env_file bash PATH "$sessions/recorded-session/sessionstart-hook-2.sh")" "$tmp/with space/.git/forge/bin:$session_path"
check "resumed eval run: exits 0, adds nothing to the context and says what it did" \
  equals "$code|$out|$err" "0||devkit plugin: exported the PATH of the session to the shell commands of this eval run"

run_hook "$resumed" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$tmp/env-file.sh"
check "resumed eval run: an environment file outside a session-env directory stays where Claude Code put it" \
  equals "$(after_env_file zsh PATH)" "$session_path"

run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1 CLAUDE_ENV_FILE="$tmp/env-file.sh"
a_repository_as_a_run_finds_it
check "the fixture: without the environment file, git add -A fails in a repository as a run finds it" \
  equals "$(last_line_of_staging_without_the_env_file)" "fatal: adding files failed"
for shell in zsh bash; do
  a_repository_as_a_run_finds_it
  check "eval run: git add -A in $shell stages the new file and leaves the devices of the sandbox out" \
    equals "$(staging_after_env_file "$shell")" "git add -A: 0
A  new.txt"
  a_repository_as_a_run_finds_it
  check "eval run: git in $shell keeps the configuration that the command's environment already holds" \
    equals "$(staging_after_env_file "$shell" GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0=agent)" "git add -A: 0
A  new.txt
agent"
done

run_hook "$fresh" CLAUDE_ENV_FILE="$tmp/env-file.sh" EVAL_EXPORT_LIMIT_IN_DAYS=365
check "outside an eval run: writes no environment file" \
  test ! -e "$tmp/env-file.sh"
check "outside an eval run: exits 0 and prints nothing" \
  equals "$code|$out|$err" "0||"

run_hook "$fresh" CLAUDE_CODE_EVAL_CONFINED=1
check "eval run without an environment file: exits 0 and says why it exported nothing" \
  equals "$code|$out|$err" "0||devkit plugin: no PATH to export, because CLAUDE_ENV_FILE is not set"

if ((failures > 0)); then
  echo "devkit hooks tests: $failures failure(s)" >&2
  exit 1
fi
echo "devkit hooks tests: ok"

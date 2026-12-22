#!/usr/bin/env bash
# Exercise the repo plugin's hook scripts against throwaway projects: the
# environment export with stub devenv and direnv commands, and the session
# start lines with real git repositories. Run through `devenv test`.
set -euo pipefail

script_tools=$1
hooks=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

working_tree_above=$(cd "$tmp" && pwd -P)
while [[ -n $working_tree_above && ! -e $working_tree_above/.git ]]; do
  working_tree_above=${working_tree_above%/*}
done
if [[ -n $working_tree_above ]]; then
  echo "repo hooks tests: the temporary directory $tmp lies in the working tree $working_tree_above, in whose repository the hooks under test would fetch, delete branches and write info/exclude; run the test with a TMPDIR outside every repository" >&2
  exit 1
fi

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
failures=0

# --- Fixture helpers ---------------------------------------------------------

bash_alone=$tmp/bash-alone
mkdir -p "$bash_alone"
ln -s "$(command -v bash)" "$bash_alone/bash"
hook_path=$bash_alone:$script_tools

# A script shaped like `devenv direnv-export`: assignments, exports, a
# function, a PATH merge and a shell hook that prints.
devenv_script=$tmp/direnv-export.sh
cat >"$devenv_script" <<'EOF'
PATH=${PATH:-}
nix_saved_PATH="$PATH"
DEVENV_PROFILE='/nix/store/0000-devenv-profile'
export DEVENV_PROFILE
TRICKY=$'it\'s "quoted"\nsecond line with $dollar and `tick`'
export TRICKY
UNEXPORTED='stays in the script'
stdenvFunction ()
{
    echo "stdenv function ran"
}
PATH='/nix/store/0000-devenv-profile/bin'
export PATH
PATH="$PATH${nix_saved_PATH:+:$nix_saved_PATH}"
shellHook='echo "shell hook ran"; cd /; cd /'
eval "${shellHook:-}"
EOF

stubs_devenv=$tmp/stubs-devenv
stubs_direnv=$tmp/stubs-direnv
mkdir -p "$stubs_devenv" "$stubs_direnv"
cat >"$stubs_devenv/devenv" <<'EOF'
#!/usr/bin/env bash
[[ "$*" == direnv-export && "${_DEVENV_CALLER-}" == direnv ]] || exit 2
echo "• Running devenv:enterShell" >&2
if [[ -n "${STUB_DEVENV_SENDS_THE_HOOK-}" ]]; then
  read -r _ _ _ hook_that_waits_in_a_command_substitution _ <"/proc/$PPID/stat"
  kill -s "$STUB_DEVENV_SENDS_THE_HOOK" "$hook_that_waits_in_a_command_substitution"
  sleep 1
fi
[[ -z "${STUB_DEVENV_LOG-}" ]] || echo "$PWD" >>"$STUB_DEVENV_LOG"
[[ -z "${STUB_DEVENV_TOUCH-}" ]] || touch "$STUB_DEVENV_TOUCH"
[[ -z "${STUB_DEVENV_FAIL-}" ]] || exit 1
cat "$STUB_DEVENV_SCRIPT"
printf 'DEVENV_ROOT=%q\nexport DEVENV_ROOT\n' "$PWD"
EOF
cat >"$stubs_direnv/direnv" <<'EOF'
#!/usr/bin/env bash
# Stub: `direnv status` reports STUB_DIRENV_ALLOWED for the .envrc here;
# `direnv export bash` prints nothing while inherited state claims the
# environment is loaded, as the real one does.
case "$*" in
  status)
    [[ -f .envrc ]] && echo "Found RC allowed ${STUB_DIRENV_ALLOWED:-0}"
    ;;
  "export bash")
    [[ -n "${DIRENV_DIFF-}" ]] || echo "export FROM_DIRENV=\$'yes';${STUB_DIRENV_IDENTITY:+export LYNGON_AGENT_IDENTITY=\$'$STUB_DIRENV_IDENTITY';}"
    ;;
  *) exit 2 ;;
esac
EOF
chmod +x "$stubs_devenv/devenv" "$stubs_direnv/direnv"

stub_identity=$tmp/stub-identity
cat >"$stub_identity" <<'EOF'
#!/usr/bin/env bash
[[ "$1 $2" == "session --root" && -d "$3" ]] || exit 2
if [[ -n "${STUB_IDENTITY_PUTS_A_FILE_AT-}" ]]; then
  rm -r "$STUB_IDENTITY_PUTS_A_FILE_AT"
  touch "$STUB_IDENTITY_PUTS_A_FILE_AT"
fi
if [[ -n "${STUB_IDENTITY_FAIL-}" ]]; then
  echo "Traceback: boom" >&2
  exit 1
fi
if [[ -n "${STUB_IDENTITY_NO_LINES-}" ]]; then
  echo
  echo "Agent identity: agents act on GitHub as you, the operator, because the stub resolved none." >&2
  exit 0
fi
echo "export GIT_AUTHOR_NAME='app[bot]'"
echo "export GH_TOKEN=\"\$(echo minted)\""
[[ -n "${STUB_IDENTITY_NO_MESSAGE-}" ]] || printf 'Agent identity: agents act as "app[bot]".\nThe second line.\n' >&2
EOF
chmod +x "$stub_identity"
identity_script=$tmp/direnv-export-identity.sh
{
  cat "$devenv_script"
  echo "LYNGON_AGENT_IDENTITY='$stub_identity'"
  echo "export LYNGON_AGENT_IDENTITY"
} >"$identity_script"

new_project() {
  local project
  project=$(mktemp -d "$tmp/project.XXXXXX")
  project=$(cd "$project" && pwd -P)
  mkdir -p "$project/.git" "$project/.devenv" "$project/apps/demo"
  touch "$project/devenv.nix" "$project/.envrc" "$project/apps/demo/devenv.nix"
  printf '%s\n' "$project/apps/demo/devenv.nix" "$project/devenv.nix" /elsewhere/devenv.nix "$project/.devenv/bootstrap/default.nix" >"$project/.devenv/input-paths.txt"
  echo "$project"
}

new_worktree() {
  local worktree=$1/.claude/worktrees/$2
  mkdir -p "$worktree/.devenv"
  echo "gitdir: $1/.git/worktrees/$2" >"$worktree/.git"
  touch "$worktree/devenv.nix" "$worktree/.envrc"
  echo "$worktree"
}

run_hook() {
  local dir=$1 project=$2 event=${3%%:*} detail=${3#*:} command field=tool_name
  shift 3
  local env_file=()
  if [[ $event == SessionStart ]]; then
    env_file=(CLAUDE_ENV_FILE="$project/env-file.sh")
    field=source
  fi
  command=$(jq -r --arg event "$event" --arg tool "$detail" '.hooks[$event][]?
    | select($event != "PreToolUse" or (.matcher as $matcher | $tool | test("^(" + $matcher + ")$")))
    | .hooks[].command | select(contains("/hooks/export-environment.sh"))' "$hooks/hooks.json")
  code=0
  out=$(cd "$dir" && env -i PATH="$stubs_devenv:$hook_path" HOME="$tmp" _=/usr/bin/env DIRENV_DIFF=inherited DIRENV_WATCHES=inherited \
    CLAUDE_PLUGIN_ROOT="${hooks%/hooks}" CLAUDE_PROJECT_DIR="$project" "${env_file[@]}" CLAUDE_PLUGIN_DATA="$tmp/plugin-data" \
    STUB_DEVENV_SCRIPT="$devenv_script" STUB_DEVENV_LOG="$project.evaluations" "$@" \
    "$bash_alone/bash" -c "${command:-exit 99}" 2>"$tmp/stderr" \
    <<<"{\"session_id\":\"session-${project##*.}\",\"hook_event_name\":\"$event\",\"$field\":\"$detail\"}") || code=$?
  err=$(<"$tmp/stderr")
}

evaluations() {
  if [[ -f $1.evaluations ]]; then wc -l <"$1.evaluations"; else echo 0; fi
}

command_runs() {
  # shellcheck disable=SC2016  # the inner shell expands $1
  (cd "$1" && env -i "$bash_alone/bash" --norc --noprofile -c 'source "$1" >/dev/null 2>&1; '"$3" bash "$2/env-file.sh")
}

command_sees() {
  command_runs "$1" "$2" "printf '%s' \"\${$3-unset}\""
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

# --- export-environment.sh ---------------------------------------------------

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup PATH="$stubs_direnv:$stubs_devenv:$hook_path"
check "direnv path: a command gets direnv's export, with the inherited direnv state cleared" \
  equals "$(command_sees "$project" "$project" FROM_DIRENV)" "yes"
check "direnv path: exits 0, prints nothing and says how it exported" \
  equals "$code|$out|$err" "0||repo plugin: exported the devenv environment of $project through direnv"

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup PATH="$stubs_direnv:$stubs_devenv:$hook_path" STUB_DIRENV_ALLOWED=1
check "direnv not allowed: falls back to devenv and says why" \
  equals "$(command_sees "$project" "$project" DEVENV_PROFILE)|$err" "/nix/store/0000-devenv-profile|repo plugin: exported the devenv environment of $project through devenv, because direnv has not allowed .envrc"

project=$(new_project)
rm "$project/.envrc"
run_hook "$project" "$project" SessionStart:startup PATH="$stubs_direnv:$stubs_devenv:$hook_path"
check "no .envrc: exports through devenv and says why" \
  equals "$(command_sees "$project" "$project" DEVENV_PROFILE)|$err" "/nix/store/0000-devenv-profile|repo plugin: exported the devenv environment of $project through devenv, because the project has no .envrc"

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup
check "no direnv: exits 0, prints nothing and says why it used devenv" \
  equals "$code|$out|$err" "0||repo plugin: exported the devenv environment of $project through devenv, because direnv is not on PATH"
check "devenv path: a command gets exactly the exported variables the devenv script added or changed" \
  equals "$(comm -13 <(cd "$project" && env -i "$bash_alone/bash" --norc --noprofile -c 'compgen -e' | sort) <(command_runs "$project" "$project" 'compgen -e' | sort) | tr '\n' ' ')" \
  "DEVENV_PROFILE DEVENV_ROOT PATH TRICKY "
# shellcheck disable=SC2016  # the inner shell expands the single-quoted script
check "devenv path: sourcing the environment file in bash prints nothing and leaves no function or variable of its own" \
  equals "$(cd "$project" && env -i "$bash_alone/bash" --norc --noprofile -c 'source "$1" || echo "source failed"; type stdenvFunction >/dev/null 2>&1 && echo defined; [[ -v lyngon_tree ]] && echo lyngon_tree; true' bash "$project/env-file.sh" 2>&1)" ""
# shellcheck disable=SC2016  # the inner shell expands the single-quoted script
check "devenv path: bash reads every value back exactly" \
  equals "$(command_runs "$project" "$project" 'printf "%s|%s|%s" "$DEVENV_PROFILE" "$TRICKY" "$PATH"')" \
  "/nix/store/0000-devenv-profile|it's \"quoted\""$'\n'"second line with \$dollar and \`tick\`|/nix/store/0000-devenv-profile/bin:$stubs_devenv:$hook_path"
# shellcheck disable=SC2016  # the inner shell expands the single-quoted script
check "devenv path: zsh, the other shell of Bash commands, reads every value back exactly" \
  equals "$(cd "$project" && env -i "$(command -v zsh)" -f -c 'source "$1"; print -rn -- "$TRICKY|$DEVENV_PROFILE|${lyngon_tree-unset}"' zsh "$project/env-file.sh")" \
  "it's \"quoted\""$'\n'"second line with \$dollar and \`tick\`|/nix/store/0000-devenv-profile|unset"

project=$(new_project)
worktree=$(new_worktree "$project" moved)
run_hook "$project" "$project" SessionStart:startup
run_hook "$worktree" "$project" PreToolUse:Bash
in_worktree=$(command_sees "$worktree" "$project" DEVENV_ROOT)
run_hook "$project" "$project" PreToolUse:Bash
in_project=$(command_sees "$project" "$project" DEVENV_ROOT)
run_hook "$project" "$project" SessionStart:resume
run_hook "$worktree" "$project" PreToolUse:Bash
check "a move into a worktree, back out, and a resume into it: each command gets the devenv environment of its own tree" \
  equals "$in_worktree|$in_project|$(command_sees "$worktree" "$project" DEVENV_ROOT)" "$worktree|$project|$worktree"

project=$(new_project)
mkdir -p "$project/tmp/scratch/.git"
run_hook "$project" "$project" SessionStart:startup
run_hook "$project/tmp/scratch" "$project" PreToolUse:Bash
check "a package directory and a repository without devenv.nix inside the tree get the tree's environment, outside every tree none" \
  equals "$(command_sees "$project/apps/demo" "$project" DEVENV_ROOT)|$(command_sees "$project/tmp/scratch" "$project" DEVENV_ROOT)|$(command_sees "$tmp" "$project" DEVENV_ROOT)|$(evaluations "$project")" \
  "$project|$project|unset|1"

project=$(new_project)
worktree=$(new_worktree "$project" kept)
run_hook "$project" "$project" SessionStart:startup
run_hook "$worktree" "$project" PreToolUse:Bash
run_hook "$project" "$project" SessionStart:compact
run_hook "$worktree" "$project" PreToolUse:Bash
check "a compaction keeps the worktree's environment: no second evaluation of it" \
  equals "$(grep -c -x "$worktree" "$project.evaluations")" "1"
run_hook "$project" "$project" SessionStart:resume PATH="$stubs_devenv:$hook_path:/resumed"
run_hook "$worktree" "$project" PreToolUse:Bash PATH="$stubs_devenv:$hook_path:/resumed"
check "a resume evaluates the worktree again, on top of the environment of the new process" \
  equals "$(grep -c -x "$worktree" "$project.evaluations")|$(command_sees "$worktree" "$project" PATH)" \
  "2|/nix/store/0000-devenv-profile/bin:$stubs_devenv:$hook_path:/resumed"

project=$(new_project)
worktree=$(new_worktree "$project" later)
rm "$project/devenv.nix"
run_hook "$project" "$project" SessionStart:startup
run_hook "$worktree" "$project" PreToolUse:Bash
check "a session launched in a tree without devenv.nix: a worktree with one still gets its environment" \
  equals "$(command_sees "$worktree" "$project" DEVENV_ROOT)" "$worktree"

project=$(new_project)
script=$(mktemp "$tmp/script.XXXXXX")
cp "$devenv_script" "$script"
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$script"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$script"
mkdir -p "$project/.devenv/bootstrap"
touch "$project/.devenv/bootstrap/default.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$script"
check "nothing the evaluation reads changed, devenv's own state aside: PreToolUse evaluates nothing and prints nothing" \
  equals "$(evaluations "$project")|$code|$out|$err" "1|0||"
echo "TRICKY=changed; export TRICKY" >>"$script"
touch "$project/apps/demo/devenv.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$script"
check "a package devenv.nix that the last evaluation read changed: the next command gets the new environment" \
  equals "$(evaluations "$project")|$(command_sees "$project" "$project" TRICKY)" "2|changed"
grep -v TRICKY "$devenv_script" >"$script"
touch "$project/devenv.local.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$script"
check "a root devenv file added: the next command gets the new environment, without a variable the evaluation dropped" \
  equals "$(evaluations "$project")|$(command_sees "$project" "$project" TRICKY)" "3|unset"
rm "$project/devenv.local.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$script"
check "a root devenv file removed: evaluates again" \
  equals "$(evaluations "$project")" "4"
touch "$project/devenv.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$script" STUB_DEVENV_TOUCH="$project/apps/demo/devenv.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$script"
check "a watched file changed while devenv evaluated: the next command evaluates again" \
  equals "$(evaluations "$project")" "6"

old_session=$tmp/plugin-data/sessions/session-unused
recent_session=$tmp/plugin-data/sessions/session-recent
mkdir -p "$old_session" "$recent_session"
touch -d "8 days ago" "$old_session"
project=$(new_project)
run_hook "$project" "$project" SessionStart:startup
check "session start removes the environments of a session unused for more than a week, and keeps a recent one" \
  equals "$(ls -d "$old_session" 2>/dev/null)|$(ls -d "$recent_session")" "|$recent_session"

project=$(new_project)
worktree=$(new_worktree "$project" broken)
script=$(mktemp "$tmp/script.XXXXXX")
cp "$devenv_script" "$script"
run_hook "$project" "$project" SessionStart:startup
touch "$project/devenv.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_FAIL=1
check "failed evaluation: commands keep the tree's previous environment" \
  equals "$(command_sees "$project" "$project" DEVENV_ROOT)" "$project"
check "failed evaluation: exits 0, says so, and tells the session" \
  equals "$code|$out|$err" "0|{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"additionalContext\":\"The devenv evaluation of $project failed, so Bash commands there keep its previous devenv environment until a devenv file changes. Run devenv shell there to see why.\"}}|repo plugin: kept the previous devenv environment of $project, because the evaluation failed; run devenv shell there to see why"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_FAIL=1
check "failed evaluation: no second try and no second message until a devenv file changes" \
  equals "$(evaluations "$project")|$out" "2|"
echo "TRICKY=fixed; export TRICKY" >>"$script"
touch "$project/devenv.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$script"
check "failed evaluation: a fix reaches the next command" \
  equals "$(evaluations "$project")|$(command_sees "$project" "$project" TRICKY)" "3|fixed"
run_hook "$worktree" "$project" PreToolUse:Bash STUB_DEVENV_FAIL=1
check "failed first evaluation of a tree: commands there run without a devenv environment, not the launch tree's, and the session is told" \
  equals "$(command_sees "$worktree" "$project" DEVENV_ROOT)|$out" \
  "unset|{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"additionalContext\":\"The devenv evaluation of $worktree failed, so Bash commands there run without its devenv environment until a devenv file changes. Run devenv shell there to see why.\"}}"

# A session runs the hook in its own locale, where a range in a bash pattern
# covers other characters than under C and C.UTF-8.
session_locale=(LC_ALL=en_US.UTF-8 LOCALE_ARCHIVE="${LOCALE_ARCHIVE-}")
check "the hook's bash has the locale en_US.UTF-8, in which a sorts before B as in no C locale; if not, LOCALE_ARCHIVE names no locale archive with en_US.UTF-8, which the wrapper test-repo-hooks sets" \
  equals "$(env -i "${session_locale[@]}" "$bash_alone/bash" -c 'if [[ a < B ]]; then echo "a before B"; else echo "B before a"; fi' 2>&1)" "a before B"

project=$(new_project)
worktree=$(new_worktree "$project" $'a backslash \\, a double quote ", U+0001 to U+001F without the newline \001\002\003\004\005\006\007\010\011\013\014\015\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037, U+007F \177 and é')
run_hook "$worktree" "$project" PreToolUse:Bash STUB_DEVENV_FAIL=1 "${session_locale[@]}"
check "failed evaluation, under en_US.UTF-8, of a worktree whose name holds a backslash, a double quote, each character below U+0020 but the newline, U+007F and é: jq reads the context back as the sentence with that name" \
  equals "$code|$(jq -r .hookSpecificOutput.additionalContext <<<"$out")" \
  "0|The devenv evaluation of $worktree failed, so Bash commands there run without its devenv environment until a devenv file changes. Run devenv shell there to see why."

# devenv records the files it read under the physical path of the project.
project=$(new_project)
ln -s "$project" "$tmp/linked"
run_hook "$tmp/linked" "$project" SessionStart:startup
touch "$project/apps/demo/devenv.nix"
run_hook "$tmp/linked" "$project" PreToolUse:Bash
check "project reached through a symbolic link: a command there gets its environment, and a package change still counts" \
  equals "$(command_sees "$tmp/linked" "$project" DEVENV_ROOT)|$(evaluations "$project")" "$project|2"

project=$(new_project)
rm "$project/devenv.nix"
run_hook "$project" "$project" SessionStart:startup
check "no devenv.nix: a command gets no devenv environment, and session start prints nothing and says why" \
  equals "$(command_sees "$project" "$project" DEVENV_ROOT)|$code|$out|$err" \
  "unset|0||repo plugin: no devenv environment to export, because no git working tree with a devenv.nix holds $project"

project=$(new_project)
rm -r "$project/.git"
run_hook "$project" "$project" SessionStart:startup
check "a devenv.nix outside every git working tree: no devenv environment, and session start says why" \
  equals "$(command_sees "$project" "$project" DEVENV_ROOT)|$err" \
  "unset|repo plugin: no devenv environment to export, because no git working tree with a devenv.nix holds $project"

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup PATH="$stubs_direnv:$hook_path"
check "no devenv on PATH: a command gets no devenv environment, and session start says why" \
  equals "$(command_sees "$project" "$project" DEVENV_ROOT)|$code|$out|$err" "unset|0||repo plugin: no devenv environment to export, because devenv is not on PATH"
run_hook "$project" "$project" PreToolUse:Bash PATH="$stubs_direnv:$hook_path"
check "no devenv on PATH: PreToolUse, which runs before every command, says nothing" \
  equals "$code|$out|$err" "0||"

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup CLAUDE_ENV_FILE=
check "no CLAUDE_ENV_FILE: writes nothing, exits 0 and says why" \
  equals "$(ls "$project/env-file.sh" 2>/dev/null)$out|$code: $err" "|0: repo plugin: no devenv environment to export, because CLAUDE_ENV_FILE is not set"

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup CLAUDE_PLUGIN_DATA=
check "no CLAUDE_PLUGIN_DATA: writes nothing, exits 0 and says why" \
  equals "$(ls "$project/env-file.sh" 2>/dev/null)$out|$code: $err" "|0: repo plugin: no devenv environment to export, because CLAUDE_PLUGIN_DATA is not set"

identity_message='"Agent identity: agents act as \"app[bot]\".\nThe second line."'

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script"
# shellcheck disable=SC2016  # the expected line holds the command substitution unexpanded
check "agent identity: the environment file ends with the lines of agent-identity" \
  equals "$(tail -n 2 "$project/env-file.sh")" "export GIT_AUTHOR_NAME='app[bot]'"$'\n''export GH_TOKEN="$(echo minted)"'
# shellcheck disable=SC2016  # the inner shell expands the single-quoted script
check "agent identity: a command runs the token line" \
  equals "$(command_runs "$project" "$project" 'printf "%s|%s" "$GH_TOKEN" "$GIT_AUTHOR_NAME"')" "minted|app[bot]"
check "agent identity: its message is the session's context, as one JSON string" \
  equals "$out" "{\"hookSpecificOutput\":{\"hookEventName\":\"SessionStart\",\"additionalContext\":$identity_message}}"
touch "$project/devenv.nix"
run_hook "$project" "$project" PreToolUse:Bash STUB_DEVENV_SCRIPT="$identity_script"
check "agent identity on a later evaluation: no message, and commands keep the identity of the session start" \
  equals "$(evaluations "$project")|$out|$(command_sees "$project" "$project" GH_TOKEN)" "2||minted"

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup PATH="$stubs_direnv:$stubs_devenv:$hook_path" STUB_DIRENV_IDENTITY="$stub_identity"
# shellcheck disable=SC2016  # the expected line holds the command substitution unexpanded
check "agent identity through direnv: the same lines and message" \
  equals "$(tail -n 1 "$project/env-file.sh")|$(grep -c additionalContext <<<"$out")" 'export GH_TOKEN="$(echo minted)"|1'

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" STUB_IDENTITY_NO_MESSAGE=1
# shellcheck disable=SC2016  # the expected line holds the command substitution unexpanded
check "agent-identity prints lines and no message: the environment file ends with the lines, and the session gets no context" \
  equals "$(tail -n 1 "$project/env-file.sh")|$code|$out" 'export GH_TOKEN="$(echo minted)"|0|'

identity_of_the_session_that_started_this_one=$tmp/identity-of-the-session-that-started-this-one
cat >"$identity_of_the_session_that_started_this_one" <<'EOF'
#!/usr/bin/env bash
echo "export INHERITED_COMMAND_RAN_WITH='$*'"
EOF
chmod +x "$identity_of_the_session_that_started_this_one"
project=$(new_project)
run_hook "$project" "$project" SessionStart:startup LYNGON_AGENT_IDENTITY="$identity_of_the_session_that_started_this_one"
check "a tree whose devenv environment names no agent-identity command, in a session whose process inherited one: the hook runs the inherited command for the tree, and the environment file ends with its line" \
  equals "$(tail -n 1 "$project/env-file.sh")" "export INHERITED_COMMAND_RAN_WITH='session --root $project'"

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" STUB_DEVENV_FAIL=1
check "failed evaluation at session start: the context says agents act as the operator" \
  grep -qF '"additionalContext":"Agent identity: agents act on GitHub as you, the operator, because the devenv evaluation failed' <<<"$out"

# What the process of a session holds that a command of another session started: the variables
# that the lines of agent-identity leave in a command, for an acting App and for a closed door.
# A repository pins the baseline that writes those lines, so the hook meets this format for as
# long as one repository keeps its pin. When the lines change, add a stand-in and keep these.
github_helper=credential.https://github.com.helper
app_helper="!/nix/store/0000-agent-identity/bin/agent-identity git-credential --installation 77 --client-id Iv23liAcmeDev --key-file /run/secrets/acme-developer-key"
refusing_helper="!/nix/store/0000-agent-identity/bin/agent-identity git-credential"
inherited_app=("GIT_AUTHOR_NAME=acme-developer[bot]" "GIT_AUTHOR_EMAIL=4242+acme-developer[bot]@users.noreply.github.com"
  "GIT_COMMITTER_NAME=acme-developer[bot]" "GIT_COMMITTER_EMAIL=4242+acme-developer[bot]@users.noreply.github.com"
  "LYNGON_AGENT_OPERATOR=Ada Operator <ada@example.com>" GH_TOKEN=ghs_inherited GIT_CONFIG_COUNT=4
  "GIT_CONFIG_KEY_0=$github_helper" GIT_CONFIG_VALUE_0=
  "GIT_CONFIG_KEY_1=$github_helper" "GIT_CONFIG_VALUE_1=$app_helper"
  GIT_CONFIG_KEY_2=url.https://github.com/.insteadOf GIT_CONFIG_VALUE_2=git@github.com:
  GIT_CONFIG_KEY_3=url.https://github.com/.insteadOf GIT_CONFIG_VALUE_3=ssh://git@github.com/)
inherited_closed_door=(GH_TOKEN=agent-identity-unavailable GIT_CONFIG_COUNT=4
  "GIT_CONFIG_KEY_0=$github_helper" GIT_CONFIG_VALUE_0=
  "GIT_CONFIG_KEY_1=$github_helper" "GIT_CONFIG_VALUE_1=$refusing_helper"
  GIT_CONFIG_KEY_2=url.https://github.com/.insteadOf GIT_CONFIG_VALUE_2=git@github.com:
  GIT_CONFIG_KEY_3=url.https://github.com/.insteadOf GIT_CONFIG_VALUE_3=ssh://git@github.com/)

session_context() {
  echo "{\"hookSpecificOutput\":{\"hookEventName\":\"SessionStart\",\"additionalContext\":\"$1\"}}"
}
inherited_app_context() {
  session_context "Agent identity: agents in this session act on GitHub as acme-developer[bot], a GitHub App's bot, and not as the operator. The session inherited that identity from the process that started it, and this session start set up none of its own, because $1. git gets its GitHub credentials from that App, and gh uses the GH_TOKEN that the session inherited, which nothing in the session renews, so gh fails once GitHub rejects that token. Tell the operator when it does, and never unset GH_TOKEN, the GIT_CONFIG_ variables or the git author to act as them."
}
inherited_app_with_a_closed_gh_context() {
  session_context "Agent identity: agents in this session act on GitHub as acme-developer[bot], a GitHub App's bot, and not as the operator, and their gh cannot reach GitHub. The session inherited that identity from the process that started it, with a GH_TOKEN that GitHub rejects, and this session start set up none of its own, because $1. git gets its GitHub credentials from that App. Tell the operator, and never unset GH_TOKEN, the GIT_CONFIG_ variables or the git author to act as them."
}
inherited_closed_door_context() {
  session_context "Agent identity: agents cannot reach GitHub in this session. The session inherited a GH_TOKEN that GitHub rejects and a git credential helper that refuses from the process that started it, where a declared App could not serve or the agent-identity command failed, and this session start set up no identity of its own, because $1. Tell the operator, and never unset GH_TOKEN or the GIT_CONFIG_ variables to act as them."
}
inherited_app_without_a_gh_token_context() {
  session_context "Agent identity: agents in this session act on GitHub as acme-developer[bot], a GitHub App's bot, through git only. The session inherited that git identity from the process that started it, with no GH_TOKEN, and this session start set up none of its own, because $1. git gets its GitHub credentials from that App. gh gets no token from GH_TOKEN and uses whatever other login it finds, an inherited GITHUB_TOKEN or the one stored on this machine, which may be the operator's. Tell the operator before any gh command, and never unset the GIT_CONFIG_ variables or the git author to act as them."
}
inherited_closed_gh_alone_context() {
  session_context "Agent identity: gh cannot reach GitHub in this session, and git uses the operator's own credentials. The session inherited a GH_TOKEN that GitHub rejects, and no git identity, from the process that started it, and this session start set up no identity of its own, because $1. Tell the operator, and never unset GH_TOKEN to act as them."
}
without() {
  local name=$1 variable
  shift
  rest=()
  for variable in "$@"; do
    [[ $variable == "$name="* ]] || rest+=("$variable")
  done
}
operator_context_of_the_stub=$(session_context "Agent identity: agents act on GitHub as you, the operator, because the stub resolved none.")
operator_context_after_a_failed_evaluation=$(session_context "Agent identity: agents act on GitHub as you, the operator, because the devenv evaluation failed, so nothing resolved an identity; a new session does once devenv shell works.")

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" STUB_IDENTITY_NO_LINES=1
check "agent-identity prints no line: its message is the context, word for word, and no line follows the loader's" \
  equals "$out|$(tail -n 1 "$project/env-file.sh")" "$operator_context_of_the_stub|unset lyngon_tree"
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" STUB_IDENTITY_NO_LINES=1 "${inherited_app[@]}"
check "agent-identity prints no line in a session that inherited an App: the context names the bot, and no line follows the loader's" \
  equals "$out|$(tail -n 1 "$project/env-file.sh")" "$(inherited_app_context "its agent-identity command resolved none for $project")|unset lyngon_tree"
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" STUB_IDENTITY_NO_LINES=1 "${inherited_closed_door[@]}"
check "agent-identity prints no line in a session that inherited a closed door: the context says that agents cannot reach GitHub" \
  equals "$out" "$(inherited_closed_door_context "its agent-identity command resolved none for $project")"
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" "${inherited_app[@]}"
check "agent-identity prints lines in a session that inherited an App: its message alone is the context" \
  equals "$out" "{\"hookSpecificOutput\":{\"hookEventName\":\"SessionStart\",\"additionalContext\":$identity_message}}"

project=$(new_project)
run_hook "$project" "$project" SessionStart:startup "${inherited_app[@]}"
check "no agent-identity command in a session that inherited an App: the context names the bot" \
  equals "$out" "$(inherited_app_context "the devenv environment of $project names no agent-identity command")"

project=$(new_project)
rm "$project/devenv.nix"
run_hook "$project" "$project" SessionStart:startup "${inherited_app[@]}"
check "no devenv.nix in a session that inherited an App: the context names the bot" \
  equals "$out" "$(inherited_app_context "no git working tree with a devenv.nix holds $project")"
run_hook "$project" "$project" PreToolUse:Bash
of_the_operator="$code|$out|$err"
run_hook "$project" "$project" PreToolUse:Bash "${inherited_app[@]}"
check "no devenv.nix at PreToolUse, which runs before every command: a session that inherited an App gets what a session that the operator started gets, nothing" \
  equals "of the operator $of_the_operator; with an inherited App $code|$out|$err" "of the operator 0||; with an inherited App 0||"

failed_evaluation_with() {
  project=$(new_project)
  run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_FAIL=1 "$@"
  why="the devenv evaluation of $project failed"
}

failed_evaluation_with "${inherited_app[@]}"
check "failed evaluation at the start of a session that inherited an App: the context names the bot" \
  equals "$out" "$(inherited_app_context "$why")"
failed_evaluation_with "${inherited_app[@]}" GH_TOKEN=agent-identity-unavailable
check "an inherited App beside the token that agent-identity writes where no App can serve: the context names the bot and says that gh cannot reach GitHub" \
  equals "$out" "$(inherited_app_with_a_closed_gh_context "$why")"
without GH_TOKEN "${inherited_app[@]}"
failed_evaluation_with "${rest[@]}"
check "an inherited App without a GH_TOKEN: the context names the bot through git only, and says that gh uses another login" \
  equals "$out" "$(inherited_app_without_a_gh_token_context "$why")"
failed_evaluation_with "${inherited_app[@]}" GH_TOKEN=
check "an inherited App beside an empty GH_TOKEN: the context of an inherited App without a GH_TOKEN" \
  equals "$out" "$(inherited_app_without_a_gh_token_context "$why")"
failed_evaluation_with GH_TOKEN=agent-identity-failed
check "the token of a failed agent-identity without a git identity: the context says that gh cannot reach GitHub, and that git uses the operator's own credentials" \
  equals "$out" "$(inherited_closed_gh_alone_context "$why")"
failed_evaluation_with "${inherited_closed_door[@]}" GH_TOKEN=ghp_operator
check "a credential helper that refuses beside an operator's own token: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
without GH_TOKEN "${inherited_closed_door[@]}"
failed_evaluation_with "${rest[@]}"
check "a credential helper that refuses without a GH_TOKEN: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
failed_evaluation_with GH_TOKEN=agent-identity-failed-2
check "a token that starts with the words of a rejected one: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
failed_evaluation_with GH_TOKEN=ghp_operator "GIT_AUTHOR_NAME=Ada Operator" GIT_CONFIG_COUNT=1 \
  "GIT_CONFIG_KEY_0=$github_helper" "GIT_CONFIG_VALUE_0=!/operator/helper"
check "an operator's own token, author and credential helper: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"

failed_evaluation_with "${inherited_app[@]}" GIT_AUTHOR_NAME=ada-operator GH_TOKEN=agent-identity-unavailable
check "an App's credential helper under a person's author, beside a rejected token: no git identity, and the context says that gh cannot reach GitHub" \
  equals "$out" "$(inherited_closed_gh_alone_context "$why")"
failed_evaluation_with "${inherited_app[@]}" 'GIT_AUTHOR_NAME=Ada "the operator" [bot]'
check "an App's credential helper under an author with a quote and a space before [bot]: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
without GIT_AUTHOR_NAME "${inherited_app[@]}"
failed_evaluation_with "${rest[@]}"
check "an App's credential helper without a git author: exits 0 with the context of a session that the operator started" \
  equals "$code|$out" "0|$operator_context_after_a_failed_evaluation"
failed_evaluation_with "GIT_AUTHOR_NAME=ci[bot]" GH_TOKEN=ghs_ci
check "a bot as git author without a credential helper: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
failed_evaluation_with "${inherited_closed_door[@]}" "GIT_AUTHOR_NAME=acme-developer[bot]"
check "a credential helper without --installation under a bot as git author: the closed door, and no App" \
  equals "$out" "$(inherited_closed_door_context "$why")"
failed_evaluation_with "${inherited_app[@]}" "GIT_CONFIG_VALUE_1=${app_helper#'!'}" GH_TOKEN=agent-identity-unavailable
check "an App's credential helper without its exclamation mark, beside a rejected token: no git identity" \
  equals "$out" "$(inherited_closed_gh_alone_context "$why")"
failed_evaluation_with "${inherited_closed_door[@]}" "GIT_CONFIG_VALUE_1=${refusing_helper#'!'}"
check "a credential helper that refuses without its exclamation mark, beside a rejected token: no git identity" \
  equals "$out" "$(inherited_closed_gh_alone_context "$why")"
failed_evaluation_with "${inherited_app[@]}" "GIT_CONFIG_VALUE_1=!/operator/helper --installation 77" GH_TOKEN=agent-identity-unavailable
check "another tool's credential helper with --installation under a bot as git author, beside a rejected token: no git identity" \
  equals "$out" "$(inherited_closed_gh_alone_context "$why")"

failed_evaluation_with "${inherited_app[@]}" GIT_CONFIG_KEY_0=core.pager GIT_CONFIG_VALUE_0=cat
check "an App's credential helper that no empty entry precedes, so that git asks the operator's own helpers first: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
failed_evaluation_with "${inherited_app[@]}" "GIT_CONFIG_KEY_2=$github_helper" "GIT_CONFIG_VALUE_2=!/operator/helper"
check "an inherited App, then a second credential helper for GitHub: git asks the App's first, and the context names the bot" \
  equals "$out" "$(inherited_app_context "$why")"
failed_evaluation_with "${inherited_app[@]}" "GIT_CONFIG_KEY_2=$github_helper" GIT_CONFIG_VALUE_2= \
  "GIT_CONFIG_KEY_3=$github_helper" "GIT_CONFIG_VALUE_3=!/operator/helper"
check "an App's credential helper, then an empty entry and another tool's: git asks the other tool alone, and the context is that of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
failed_evaluation_with "${inherited_app[@]//github.com/gitlab.com}"
check "an App's lines for another host than the GitHub server: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
failed_evaluation_with GITHUB_SERVER_URL=https://github.example.com// "${inherited_app[@]//github.com/github.example.com}"
check "an inherited App of the GitHub server that GITHUB_SERVER_URL names with two trailing slashes: the context names the bot" \
  equals "$out" "$(inherited_app_context "$why")"
failed_evaluation_with "${inherited_app[@]}" GITHUB_SERVER_URL=
check "an inherited App under an empty GITHUB_SERVER_URL, which agent-identity reads as github.com: the context names the bot" \
  equals "$out" "$(inherited_app_context "$why")"
without GIT_CONFIG_VALUE_0 "${inherited_app[@]}"
failed_evaluation_with "${rest[@]}"
check "an inherited App whose empty entry has no value variable, where git itself stops: the hook exits 0 and reads the entry as empty, so the context names the bot" \
  equals "$code|$out" "0|$(inherited_app_context "$why")"

failed_evaluation_with "${inherited_app[@]}" GIT_CONFIG_COUNT=two
check "an inherited App under a GIT_CONFIG_COUNT that is a word of three letters, as many as the digits that the hook reads: exits 0 with the context of a session that the operator started" \
  equals "$code|$out" "0|$operator_context_after_a_failed_evaluation"
failed_evaluation_with "${inherited_app[@]}" "GIT_CONFIG_COUNT=0+BASH_VERSINFO[\$(touch $tmp/the-count-ran-a-command)]"
check "an inherited App under a GIT_CONFIG_COUNT that holds a command in a subscript: the command does not run, and the hook exits 0 with the context of a session that the operator started" \
  equals "$code|$out|$(ls "$tmp/the-count-ran-a-command" 2>/dev/null)" "0|$operator_context_after_a_failed_evaluation|"
inherited_app_after_six_entries=("GIT_AUTHOR_NAME=acme-developer[bot]" GH_TOKEN=ghs_inherited GIT_CONFIG_COUNT=08
  "GIT_CONFIG_KEY_6=$github_helper" GIT_CONFIG_VALUE_6= "GIT_CONFIG_KEY_7=$github_helper" "GIT_CONFIG_VALUE_7=$app_helper")
for index in 0 1 2 3 4 5; do
  inherited_app_after_six_entries+=("GIT_CONFIG_KEY_$index=core.pager" "GIT_CONFIG_VALUE_$index=cat")
done
failed_evaluation_with "${inherited_app_after_six_entries[@]}"
check "an inherited App in the last two of eight entries under a GIT_CONFIG_COUNT of 08, which git reads as eight: the context names the bot, and bash reports no error" \
  equals "$code|$out|$err" "0|$(inherited_app_context "$why")|repo plugin: kept the previous devenv environment of $project, because the evaluation failed; run devenv shell there to see why"
failed_evaluation_with "${inherited_app[@]}" GIT_CONFIG_COUNT=0004
check "an inherited App under a GIT_CONFIG_COUNT of 0004, which git reads as four: the context names the bot" \
  equals "$out" "$(inherited_app_context "$why")"
failed_evaluation_with "${inherited_app[@]}" "GIT_CONFIG_COUNT= 4"
check "an inherited App under a GIT_CONFIG_COUNT with a space before the 4, which git reads as four: the context names the bot" \
  equals "$out" "$(inherited_app_context "$why")"
failed_evaluation_with "${inherited_app[@]}" GIT_CONFIG_COUNT=+4
check "an inherited App under a GIT_CONFIG_COUNT of +4, which git reads as four: the context names the bot" \
  equals "$out" "$(inherited_app_context "$why")"
failed_evaluation_with "${inherited_app[@]}" GIT_CONFIG_COUNT=1
check "an App's credential helper in the entry at GIT_CONFIG_COUNT, which git does not read: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"
failed_evaluation_with "${inherited_app[@]}" GIT_CONFIG_COUNT=5
check "an inherited App under a GIT_CONFIG_COUNT above its entries, where git itself stops: the hook exits 0, and the context names the bot" \
  equals "$code|$out" "0|$(inherited_app_context "$why")"
failed_evaluation_with "${inherited_app[@]}" GIT_CONFIG_COUNT=1004
check "an inherited App under a GIT_CONFIG_COUNT of 1004, above the three digits that the hook reads: the context of a session that the operator started" \
  equals "$out" "$operator_context_after_a_failed_evaluation"

stand_ins=$tmp/stand-ins
asked=$tmp/asked
mkdir -p "$stand_ins"
stand_in() {
  printf '#!/usr/bin/env bash\necho "%s $*" >>%q\n%s\n' "$1" "$asked" "$2" >"$stand_ins/$1"
  chmod +x "$stand_ins/$1"
}
stand_in operator-helper "printf 'username=operator\npassword=operator-secret\n'"
stand_in app-helper "printf 'username=x-access-token\npassword=ghs_of_the_inherited_app\n'"
stand_in askpass "echo typed-at-a-prompt"
stand_in ssh "exit 255"
printf '[credential]\n\thelper = !%s general\n[credential "https://github.com"]\n\thelper = !%s github\n' \
  "$stand_ins/operator-helper" "$stand_ins/operator-helper" >"$tmp/gitconfig-of-the-operator"
# zsh sources /etc/zshenv whatever its options say, and the one that NixOS writes replaces the
# PATH unless __ETC_ZSHENV_SOURCED says that it ran already.
operator=(GIT_CONFIG_GLOBAL="$tmp/gitconfig-of-the-operator" GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
  GIT_ASKPASS="$stand_ins/askpass" GIT_SSH_COMMAND="$stand_ins/ssh" __ETC_ZSHENV_SOURCED=1)
inherited_app_whose_helper_is_a_stand_in=("${inherited_app[@]}"
  "GIT_CONFIG_VALUE_1=!$stand_ins/app-helper git-credential --installation 77 --client-id Iv23liAcmeDev --key-file /run/secrets/acme-developer-key")
zsh_alone=$(dirname "$(command -v zsh)")

start_where_agent_identity_fails() {
  held_by_the_process=("$@")
  project=$(new_project)
  run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" STUB_IDENTITY_FAIL=1 "$@"
}

command_of_that_session() {
  local shell=$1 script=$2
  : >"$asked"
  (cd "$project" && env -i PATH="$hook_path:$zsh_alone" HOME="$tmp" "${operator[@]}" "${held_by_the_process[@]}" \
    "$shell" -c "$script" "$shell" "$project/env-file.sh" 2>&1 </dev/null)
  echo "asked: $(paste -sd ';' "$asked")"
}

# shellcheck disable=SC2016  # the shell of the command expands the script
reads_the_environment_file='source "$1"'
fills_for_github='printf "protocol=https\nhost=github.com\n\n" | git credential fill'
git_is_told_to_quit="fatal: credential helper '!agent_identity_failed() { echo quit=1; }; agent_identity_failed git-credential' told us to quit"
nobody_was_asked="asked: "

no_devenv_nix=$(mktemp -d "$tmp/no-devenv-nix.XXXXXX")
no_devenv_nix=$(cd "$no_devenv_nix" && pwd -P)
starts_a_session_that_sets_up_no_identity="cd '$no_devenv_nix' && CLAUDE_PLUGIN_DATA='$no_devenv_nix/plugin-data' CLAUDE_ENV_FILE='$no_devenv_nix/env-file.sh' '$hooks/export-environment.sh' SessionStart <<<'{\"session_id\":\"nested\",\"hook_event_name\":\"SessionStart\",\"source\":\"startup\"}' 2>/dev/null"
told_that_agents_cannot_reach_github=$(inherited_closed_door_context "no git working tree with a devenv.nix holds $no_devenv_nix")

lines_that_shut_gh_and_git=$(
  cat <<'EOF'
export GH_TOKEN='agent-identity-failed'
export GIT_CONFIG_COUNT=${GIT_CONFIG_COUNT+${GIT_CONFIG_COUNT#"${GIT_CONFIG_COUNT%%[1-9]*}"}}
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 0))=credential.helper
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 0))=''
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 1))=credential.helper
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 1))='!agent_identity_failed() { echo quit=1; }; agent_identity_failed git-credential'
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 2))=protocol.ssh.allow
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 2))=never
export GIT_CONFIG_COUNT=$((GIT_CONFIG_COUNT + 3))
EOF
)

start_where_agent_identity_fails
check "agent-identity fails: after the loader's lines, the environment file holds the lines that shut gh and git, whole" \
  equals "$(tail -n +4 "$project/env-file.sh")" "unset lyngon_tree"$'\n'"$lines_that_shut_gh_and_git"
check "agent-identity fails: the context says that agents cannot reach GitHub, what is shut, what to do, and what the command printed, whole" \
  equals "$out" "$(session_context "Agent identity: agents cannot reach GitHub in this session, because $stub_identity failed. gh holds a GH_TOKEN that GitHub rejects, and git gets no credentials for any host and opens no ssh connection. Tell the operator, and never unset GH_TOKEN or the GIT_CONFIG_ variables to act as them. A fix takes effect in a new session. The command printed: Traceback: boom")"
for shell in bash zsh; do
  check "agent-identity fails in a session whose process holds no identity, read in $shell: GH_TOKEN is the value that GitHub rejects, git credential fill for github.com is refused, and neither helper of the operator nor askpass is asked" \
    equals "$(command_of_that_session "$shell" "$reads_the_environment_file; echo \"\$GH_TOKEN\"; $fills_for_github")" \
    "agent-identity-failed"$'\n'"$git_is_told_to_quit"$'\n'"$nobody_was_asked"
  check "agent-identity fails in a session whose process holds no GIT_CONFIG_COUNT, read in $shell under nounset: git credential fill for github.com is refused" \
    equals "$(command_of_that_session "$shell" "set -u; $reads_the_environment_file; $fills_for_github")" \
    "$git_is_told_to_quit"$'\n'"$nobody_was_asked"
done
check "agent-identity fails: a remote over ssh is refused, and the ssh command does not run" \
  equals "$(command_of_that_session bash "$reads_the_environment_file; git ls-remote git@gitlab.example:acme/widgets.git")" \
  "fatal: transport 'ssh' not allowed"$'\n'"$nobody_was_asked"
check "agent-identity fails, then a command of that session starts a session that sets up no identity: the context says that agents cannot reach GitHub" \
  equals "$(command_of_that_session bash "$reads_the_environment_file; $starts_a_session_that_sets_up_no_identity")" \
  "$told_that_agents_cannot_reach_github"$'\n'"$nobody_was_asked"

start_where_agent_identity_fails "${inherited_app_whose_helper_is_a_stand_in[@]}"
for shell in bash zsh; do
  check "agent-identity fails in a session whose process inherited an App, read in $shell: git credential fill for github.com is refused, and neither the App's helper, a helper of the operator nor askpass is asked" \
    equals "$(command_of_that_session "$shell" "$reads_the_environment_file; $fills_for_github")" \
    "$git_is_told_to_quit"$'\n'"$nobody_was_asked"
done
check "agent-identity fails in a session whose process inherited an App, then a command of that session starts a session that sets up no identity: the context says that agents cannot reach GitHub, and names no bot" \
  equals "$(command_of_that_session bash "$reads_the_environment_file; $starts_a_session_that_sets_up_no_identity")" \
  "$told_that_agents_cannot_reach_github"$'\n'"$nobody_was_asked"

start_where_agent_identity_fails "${inherited_app_whose_helper_is_a_stand_in[@]}" GITHUB_SERVER_URL=ftp://nowhere
for shell in bash zsh; do
  check "agent-identity fails in a session whose process inherited an App and a GITHUB_SERVER_URL of ftp://nowhere, read in $shell: git credential fill for github.com is refused, and nobody is asked" \
    equals "$(command_of_that_session "$shell" "$reads_the_environment_file; $fills_for_github")" \
    "$git_is_told_to_quit"$'\n'"$nobody_was_asked"
done
check "agent-identity fails under a GITHUB_SERVER_URL of ftp://nowhere, then a command of that session starts a session that sets up no identity: the context says that agents cannot reach GitHub" \
  equals "$(command_of_that_session bash "$reads_the_environment_file; $starts_a_session_that_sets_up_no_identity")" \
  "$told_that_agents_cannot_reach_github"$'\n'"$nobody_was_asked"

agent_identity_fails_after_operator_entries() {
  local count_as_written=$1 number=$2 kept=$3 entries=() index shell
  for ((index = 0; index < number; index++)); do
    entries+=("GIT_CONFIG_KEY_$index=operator.entry" "GIT_CONFIG_VALUE_$index=$index")
  done
  start_where_agent_identity_fails GIT_CONFIG_COUNT="$count_as_written" "${entries[@]}"
  for shell in bash zsh; do
    check "agent-identity fails after an operator's $number entries, counted as '$count_as_written', read in $shell: git keeps the $number, and git credential fill for github.com is refused" \
      equals "$(command_of_that_session "$shell" "$reads_the_environment_file; git config --get-all operator.entry | paste -sd ' '; $fills_for_github")" \
      "$kept"$'\n'"$git_is_told_to_quit"$'\n'"$nobody_was_asked"
  done
}
agent_identity_fails_after_operator_entries 2 2 "0 1"
agent_identity_fails_after_operator_entries 08 8 "0 1 2 3 4 5 6 7"
agent_identity_fails_after_operator_entries 010 10 "0 1 2 3 4 5 6 7 8 9"
agent_identity_fails_after_operator_entries " +010" 10 "0 1 2 3 4 5 6 7 8 9"

hook_failed="the repo plugin's hook that sets one up failed with exit status 1"
touch "$tmp/a-file"
project=$(new_project)
run_hook "$project" "$project" SessionStart:startup CLAUDE_PLUGIN_DATA="$tmp/a-file/plugin-data"
check "a CLAUDE_PLUGIN_DATA in which no directory can be made, in a session that the operator started: the hook fails with exit 1 and no context" \
  equals "$code|$out" "1|"
run_hook "$project" "$project" SessionStart:startup CLAUDE_PLUGIN_DATA="$tmp/a-file/plugin-data" "${inherited_app[@]}"
check "a CLAUDE_PLUGIN_DATA in which no directory can be made, in a session that inherited an App: exits 0, and the context names the bot" \
  equals "$code|$out" "0|$(inherited_app_context "$hook_failed")"
run_hook "$project" "$project" SessionStart:startup CLAUDE_ENV_FILE="$tmp/a-file/env-file.sh" "${inherited_app[@]}"
check "a CLAUDE_ENV_FILE whose directory cannot be made, in a session that inherited an App: exits 0, and the context names the bot" \
  equals "$code|$out" "0|$(inherited_app_context "$hook_failed")"
run_hook "$project" "$project" SessionStart:startup CLAUDE_ENV_FILE="$tmp/a-file/env-file.sh" "${inherited_closed_door[@]}"
check "a CLAUDE_ENV_FILE whose directory cannot be made, in a session that inherited a closed door: exits 0, and the context says that agents cannot reach GitHub" \
  equals "$code|$out" "0|$(inherited_closed_door_context "$hook_failed")"
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" \
  CLAUDE_ENV_FILE="$project/session-of-the-operator/env-file.sh" STUB_IDENTITY_PUTS_A_FILE_AT="$project/session-of-the-operator"
check "the environment file can no longer be written once agent-identity has printed its lines, in a session that the operator started: the hook fails with exit 1, and the message of lines that no command reads is no context" \
  equals "$code|$out" "1|"
run_hook "$project" "$project" SessionStart:startup STUB_DEVENV_SCRIPT="$identity_script" \
  CLAUDE_ENV_FILE="$project/nested-session/env-file.sh" STUB_IDENTITY_PUTS_A_FILE_AT="$project/nested-session" "${inherited_app[@]}"
check "the environment file can no longer be written once agent-identity has printed its lines, in a session that inherited an App: exits 0, and the context names the bot that the session inherited" \
  equals "$code|$out" "0|$(inherited_app_context "$hook_failed")"

hook_ended="the repo plugin's hook that sets one up ended before it finished"
project=$(new_project)
run_hook "$project" "$project" SessionStart:startup "${inherited_app[@]}" STUB_DEVENV_SENDS_THE_HOOK=TERM
check "SIGTERM, which Claude Code sends a hook at its timeout, while the hook waits for devenv, in a session that inherited an App: the hook dies of the signal, and the context names the bot and says that the hook ended before it finished" \
  equals "$code|$out" "143|$(inherited_app_context "$hook_ended")"
shell_hook_sends_sigterm=$tmp/direnv-export-whose-shell-hook-sends-sigterm.sh
{
  cat "$devenv_script"
  # shellcheck disable=SC2016  # the subshell that evaluates the script expands $$ to the hook's process
  echo 'kill -s TERM $$; sleep 1'
} >"$shell_hook_sends_sigterm"
project=$(new_project)
run_hook "$project" "$project" SessionStart:startup "${inherited_app[@]}" STUB_DEVENV_SCRIPT="$shell_hook_sends_sigterm"
check "SIGTERM while the hook waits for the shell hook of the devenv environment, where bash holds the status 1 of the test before it, in a session that inherited an App: the context gives the same reason, and no exit status of a hook that failed" \
  equals "$code|$out" "143|$(inherited_app_context "$hook_ended")"

# --- session-start.sh --------------------------------------------------------

commit() {
  git -C "$1" -c user.name=test -c user.email=test@example.com -c commit.gpgsign=false commit -q --allow-empty -m "$2"
}

upstream_clone() {
  local behind=$1 dir i
  dir=$(mktemp -d "$tmp/git.XXXXXX")
  git init -q --bare -b main "$dir/origin.git"
  git init -q -b main "$dir/other"
  git -C "$dir/other" remote add origin "$dir/origin.git"
  commit "$dir/other" base
  git -C "$dir/other" push -q origin main
  git clone -q "$dir/origin.git" "$dir/clone"
  for ((i = 1; i <= behind; i++)); do
    commit "$dir/other" "upstream $i"
    git -C "$dir/other" push -q origin main
  done
  echo "$dir/clone"
}

squash_merge_on_origin() {
  local clone=$1 branch=$2 github said
  github=$(mktemp -d "$tmp/github.XXXXXX")
  git clone -q "$(git -C "$clone" remote get-url origin)" "$github"
  said=$(git -C "$github" -c user.name=test -c user.email=test@example.com merge -q --squash "origin/$branch" 2>&1) || {
    echo "$said" >&2
    return 1
  }
  commit "$github" "squash of $branch"
  git -C "$github" push -q origin main
  git -C "$github" push -q origin --delete "$branch"
}

commit_file() {
  printf '%s\n' "$3" >"$1/$2"
  git -C "$1" add "$2"
  commit "$1" "$4"
}

pushed_branch() {
  git -C "$1" switch -q -c "$2" main
  commit_file "$1" "$3" "$4" "$2"
  git -C "$1" push -q -u origin "$2"
  git -C "$1" switch -q main
}

change_on_origin() {
  local github
  github=$(mktemp -d "$tmp/github.XXXXXX")
  git clone -q "$(git -C "$1" remote get-url origin)" "$github"
  commit_file "$github" "$2" "$3" "$4"
  git -C "$github" push -q origin main
}

branches() {
  git -C "$1" for-each-ref --format='%(refname:lstrip=2)' refs/heads | tr '\n' ' '
}

run_session_event() {
  local session=$1 dir=$2 event=${3%%:*} source=${3#*:} command fields
  shift 3
  fields="\"session_id\":\"$session\",\"hook_event_name\":\"$event\""
  [[ $event != SessionStart ]] || fields+=",\"source\":\"$source\""
  [[ $event != UserPromptSubmit ]] || fields+=",\"prompt\":\"carry on\""
  command=$(jq -r --arg event "$event" '.hooks[$event][]?.hooks[].command | select(endswith("/hooks/session-start.sh"))' "$hooks/hooks.json")
  code=0
  out=$(cd "$dir" && env -i PATH="$hook_path" HOME="$tmp" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
    CLAUDE_PLUGIN_ROOT="${hooks%/hooks}" CLAUDE_PROJECT_DIR="$dir" CLAUDE_PLUGIN_DATA="$tmp/plugin-data" "$@" \
    "$bash_alone/bash" -c "${command:-exit 99}" 2>"$tmp/stderr" <<<"{$fields}") || code=$?
  err=$(<"$tmp/stderr")
}

run_session_start() {
  local dir=$1
  shift
  run_session_event started "$dir" SessionStart:startup "$@"
}

run_session_start "$(upstream_clone 2)"
check "two commits behind since the last fetch: the hook fetches, and one line says so, with the command" \
  equals "$code|$out|$err" "0|The current branch is 2 commits behind its upstream; fast-forward before starting: \`git pull --ff-only\`.|"

run_session_start "$(upstream_clone 1)"
check "one commit behind: the singular" \
  equals "$out" "The current branch is 1 commit behind its upstream; fast-forward before starting: \`git pull --ff-only\`."

clone=$(upstream_clone 0)
commit "$clone" ahead
run_session_start "$clone"
check "up to date or ahead: nothing" equals "$code|$out|$err" "0||"

clone=$(upstream_clone 2)
git -C "$clone" switch -q -c feat/next
run_session_start "$clone"
check "main behind origin/main, on a feature branch: one line saying so, with the branch to start from" \
  equals "$code|$out|$err" "0|The local main is 2 commits behind origin/main. Start every new branch from origin/main, not from main.|"

clone=$(upstream_clone 0)
git -C "$clone" switch -q -c feat/merged
commit "$clone" work
git -C "$clone" push -q -u origin feat/merged
squash_merge_on_origin "$clone" feat/merged
run_session_start "$clone"
check "on a branch whose upstream was deleted at its merge: says so, and that main is behind" \
  equals "$code|$out|$err" "0|The current branch, feat/merged, tracks origin/feat/merged, which no longer exists, as when a pull request merges and GitHub deletes its branch. Before you work on feat/merged again, check whether its pull request merged. Start new work on a new branch from origin/main."$'\n'"The local main is 1 commit behind origin/main. Start every new branch from origin/main, not from main.|"

clone=$(upstream_clone 2)
git -C "$clone" fetch -q
git -C "$clone" switch -q -c feat/next
git -C "$clone" config remote.origin.uploadpack 'sleep 60; git-upload-pack'
start=$EPOCHREALTIME
run_session_start "$clone"
seconds=$(((${EPOCHREALTIME/./} - ${start/./}) / 1000000))
timeout=$(jq '.hooks.SessionStart[].hooks[] | select(.command | endswith("/hooks/session-start.sh")) | .timeout' "$hooks/hooks.json")
check "origin never answers: says it could not fetch, then what the last fetch saw" \
  equals "$code|$out|$err" "0|Could not fetch origin at session start (no answer within 10 s), so what this session knows of origin dates from the last fetch. Before you start a branch, fetch again. If that fetch fails too, say so."$'\n'"The local main is 2 commits behind origin/main. Start every new branch from origin/main, not from main.|"
check "origin never answers: the hook ends in $seconds s, before its timeout of $timeout s in hooks.json" \
  test "$seconds" -lt "$timeout"

clone=$(upstream_clone 0)
git -C "$clone" remote set-url origin "$tmp/missing.git"
run_session_start "$clone"
check "origin unreachable: says it could not fetch, with git's reason" \
  equals "$code|$out|$err" "0|Could not fetch origin at session start (fatal: '$tmp/missing.git' does not appear to be a git repository), so what this session knows of origin dates from the last fetch. Before you start a branch, fetch again. If that fetch fails too, say so.|"

dir=$(mktemp -d "$tmp/git.XXXXXX")
git init -q -b main "$dir"
commit "$dir" only
run_session_start "$dir"
check "no upstream: nothing" equals "$code|$out|$err" "0||"

run_session_start "$(mktemp -d "$tmp/plain.XXXXXX")"
check "not a git repository: nothing" equals "$code|$out|$err" "0||"

clone=$(upstream_clone 3)
printf '{\n  lyngon.enable = true;\n  lyngon.structure.enable = true;\n}\n' >"$clone/devenv.nix"
run_session_start "$clone"
check "structure marker and behind: the structure text, then the line" \
  equals "$out" "$(cat "$hooks/session-start-structure.txt")"$'\n'"The current branch is 3 commits behind its upstream; fast-forward before starting: \`git pull --ff-only\`."

dir=$(mktemp -d "$tmp/plain.XXXXXX")
echo "This repository follows the Lyngon structure. Packages are laid out by kind." >"$dir/CLAUDE.md"
run_session_start "$dir"
check "the sentence in an agent file is no marker: nothing" equals "$code|$out|$err" "0||"

dir=$(mktemp -d "$tmp/plain.XXXXXX")
printf '{\n  # lyngon.structure.enable = true;\n  lyngon.structure.enable = false;\n}\n' >"$dir/devenv.nix"
run_session_start "$dir"
check "the option commented out or false: nothing" equals "$code|$out|$err" "0||"

hook_path_without_git=$bash_alone
IFS=: read -ra script_tool_directories <<<"$script_tools"
for directory in "${script_tool_directories[@]}"; do
  [[ -x $directory/git ]] || hook_path_without_git+=:$directory
done

dir=$(mktemp -d "$tmp/git.XXXXXX")
git init -q -b main "$dir"
commit "$dir" only
printf '{\n  lyngon.structure.enable = true;\n}\n' >"$dir/devenv.nix"
mkdir -p "$dir/apps/demo"
exclude=$dir/.git/info/exclude
before=$(<"$exclude")
run_session_start "$dir/apps/demo" PATH="$hook_path_without_git"
check "structure marker, started in a directory of the repository, no git on the PATH: the structure text, and info/exclude stays as it was" \
  equals "$code|$out|$err|$(<"$exclude")" "0|$(cat "$hooks/session-start-structure.txt")||$before"
run_session_start "$dir/apps/demo"
check "structure marker, started in a directory of the repository: the structure text" \
  equals "$code|$out|$err" "0|$(cat "$hooks/session-start-structure.txt")|"

clone=$(upstream_clone 0)
exclude=$clone/.git/info/exclude
before=$(<"$exclude")
run_session_start "$clone"
run_session_start "$clone"
mkdir -p "$clone/.claude/worktrees/session"
touch "$clone/.claude/worktrees/session/file"
check "no rule ignores .claude/worktrees/: session start adds one to info/exclude after what was there, once over two starts, and says nothing" \
  equals "$code|$out|$err|$(<"$exclude")|$(git -C "$clone" status --porcelain)" "0|||$before"$'\n'"/.claude/worktrees/|"

clone=$(upstream_clone 0)
rm "$clone/.git/info/exclude"
run_session_start "$clone"
check "no info/exclude: session start writes it with the rule alone" equals "$(<"$clone/.git/info/exclude")" "/.claude/worktrees/"

clone=$(upstream_clone 0)
echo ".claude/" >"$clone/.gitignore"
before=$(<"$clone/.git/info/exclude")
run_session_start "$clone"
check "a .gitignore rule covers .claude/worktrees/ already: info/exclude stays as it was" \
  equals "$(<"$clone/.git/info/exclude")" "$before"

clone=$(upstream_clone 0)
git -C "$clone" worktree add -q -b worktree-linked "$clone/.claude/worktrees/linked"
run_session_start "$clone/.claude/worktrees/linked"
check "session start in a linked worktree: the rule goes into the info/exclude that the clone's worktrees share" \
  equals "$(tail -n 1 "$clone/.git/info/exclude")|$(git -C "$clone" status --porcelain)" "/.claude/worktrees/|"

clone=$(upstream_clone 1)
worktree=$clone/.claude/worktrees/resumed
git -C "$clone" worktree add -q -b worktree-resumed "$worktree"
printf '{\n  lyngon.structure.enable = true;\n}\n' >"$worktree/devenv.nix"
worktree_lines="$(cat "$hooks/session-start-structure.txt")"$'\n'"The local main is 1 commit behind origin/main. Start every new branch from origin/main, not from main."
run_session_event resumed-into-its-worktree "$clone" SessionStart:resume
resumed="$code|$out|$err"
run_session_event resumed-into-its-worktree "$worktree" UserPromptSubmit CLAUDE_PROJECT_DIR="$clone"
first_prompt="$code|$out|$err"
run_session_event resumed-into-its-worktree "$worktree" UserPromptSubmit CLAUDE_PROJECT_DIR="$clone"
check "a worktree session resumed from a launch tree whose branch is behind: the resume says nothing of a tree, its first prompt, in the worktree, gets the worktree's lines, and the next prompt nothing" \
  equals "resume $resumed; first prompt $first_prompt; next prompt $code|$out|$err" "resume 0||; first prompt 0|$worktree_lines|; next prompt 0||"

run_session_event moved-into-a-worktree "$worktree" SessionStart:compact CLAUDE_PROJECT_DIR="$clone"
check "a compaction after a move into a worktree: the worktree's lines, though CLAUDE_PROJECT_DIR names the launch tree" \
  equals "$code|$out|$err" "0|$worktree_lines|"

run_session_event resumed-then-compacted "$clone" SessionStart:resume
run_session_event resumed-then-compacted "$worktree" SessionStart:compact CLAUDE_PROJECT_DIR="$clone"
compacted="$code|$out|$err"
run_session_event resumed-then-compacted "$worktree" UserPromptSubmit CLAUDE_PROJECT_DIR="$clone"
check "a resume whose first turn is /compact, which submits no prompt: the compaction gives the worktree's lines, and the prompt after it nothing" \
  equals "compaction $compacted; prompt $code|$out|$err" "compaction 0|$worktree_lines|; prompt 0||"

untold=$tmp/plugin-data-untold/resumed-without-tree-lines
mkdir -p "$untold"
touch -d "8 days ago" "$untold/resumed-long-ago"
touch "$untold/resumed-recently"
run_session_event resumed-now "$(upstream_clone 0)" SessionStart:resume CLAUDE_PLUGIN_DATA="$tmp/plugin-data-untold"
check "a resume forgets the sessions resumed more than a week ago that never got a prompt, and keeps a recent one" \
  equals "$(cd "$untold" && echo *)" "resumed-now resumed-recently"

clone=$(upstream_clone 0)
commit_file "$clone" shared.txt one "the shared line"
git -C "$clone" push -q origin main
git -C "$clone" branch worktree-agent-left-behind
pushed_branch "$clone" feat/squashed squashed.txt squashed
pushed_branch "$clone" feat/conflicting shared.txt two
pushed_branch "$clone" feat/unmerged unmerged.txt unmerged
pushed_branch "$clone" feat/in-locked-worktree in-locked-worktree.txt in-locked-worktree
pushed_branch "$clone" feat/rebasing rebasing.txt rebasing
for branch in feat/squashed feat/conflicting feat/in-locked-worktree feat/rebasing; do
  squash_merge_on_origin "$clone" "$branch"
done
change_on_origin "$clone" shared.txt three "a later change to the shared line"
git -C "$clone" worktree add -q --lock -b worktree-locked "$clone/.claude/worktrees/locked"
git -C "$clone/.claude/worktrees/locked" switch -q feat/in-locked-worktree
git -C "$clone" worktree add -q "$clone/.claude/worktrees/rebasing" feat/rebasing
git -C "$clone/.claude/worktrees/rebasing" rebase -q --exec false HEAD~1 >/dev/null 2>&1 || true
squashed=$(git -C "$clone" rev-parse feat/squashed)
conflicting=$(git -C "$clone" rev-parse feat/conflicting)
left_behind=$(git -C "$clone" rev-parse worktree-agent-left-behind)
created_with_the_locked_worktree=$(git -C "$clone" rev-parse worktree-locked)
run_session_start "$clone"
check "branches whose squash merge is on origin/main, the merge of one conflicting with a later change, a branch left at an older commit of it, and the branch worktree-locked while .claude/worktrees/locked has another branch checked out are deleted and named with their tips; work, a locked worktree's branch and a branch a worktree is rebasing stay" \
  equals "$code|$out|$err|$(branches "$clone")|$(git -C "$clone/.claude/worktrees/rebasing" rev-parse --abbrev-ref HEAD)" \
  "0|The current branch is 5 commits behind its upstream; fast-forward before starting: \`git pull --ff-only\`."$'\n'"Deleted the local branches whose changes are already in origin/main: feat/conflicting at $conflicting, feat/squashed at $squashed, worktree-agent-left-behind at $left_behind, worktree-locked at $created_with_the_locked_worktree. To restore one, run \`git branch <branch> <commit>\`.||feat/in-locked-worktree feat/rebasing feat/unmerged main |HEAD"

slow_git=$tmp/slow-git
mkdir -p "$slow_git"
cat >"$slow_git/git" <<EOF
#!$(command -v bash)
[[ " \$* " != *" cherry "* ]] || exec sleep 60
exec $(PATH=$script_tools command -v git) "\$@"
EOF
chmod +x "$slow_git/git"
clone=$(upstream_clone 0)
commit_file "$clone" shared.txt one "the shared line"
git -C "$clone" push -q origin main
pushed_branch "$clone" feat/001-merges-cleanly clean.txt clean
pushed_branch "$clone" feat/002-needs-the-patch-id shared.txt two
pushed_branch "$clone" feat/003-after-the-budget late.txt late
for branch in feat/001-merges-cleanly feat/002-needs-the-patch-id feat/003-after-the-budget; do
  squash_merge_on_origin "$clone" "$branch"
done
change_on_origin "$clone" shared.txt three "a later change to the shared line"
git -C "$clone" fetch -q --prune
git -C "$clone" merge -q --ff-only origin/main
git -C "$clone" config remote.origin.uploadpack 'sleep 60; git-upload-pack'
clean=$(git -C "$clone" rev-parse feat/001-merges-cleanly)
start=$EPOCHREALTIME
run_session_start "$clone" PATH="$slow_git:$hook_path"
seconds=$(((${EPOCHREALTIME/./} - ${start/./}) / 1000000))
check "origin never answers and a branch test never ends: that branch stays, so do the branches after it, and the hook ends in $seconds s, before its timeout of $timeout s" \
  equals "$code|$out|$(branches "$clone")|$((seconds < timeout))" \
  "0|Could not fetch origin at session start (no answer within 10 s), so what this session knows of origin dates from the last fetch. Before you start a branch, fetch again. If that fetch fails too, say so."$'\n'"Deleted the local branches whose changes are already in origin/main: feat/001-merges-cleanly at $clean. To restore one, run \`git branch <branch> <commit>\`.|feat/002-needs-the-patch-id feat/003-after-the-budget main |1"

if ((failures > 0)); then
  echo "repo hooks tests: $failures failure(s)" >&2
  exit 1
fi
echo "repo hooks tests: ok"

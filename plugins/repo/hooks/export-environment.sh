#!/usr/bin/env bash
# Claude Code captures its own environment once, at start, and gives
# $CLAUDE_ENV_FILE, which it runs before every Bash command, only to
# SessionStart, CwdChanged and FileChanged hooks, none of which runs in the
# new tree when a session enters or leaves a worktree or resumes into one,
# while CLAUDE_PROJECT_DIR stays at the launch tree.
set -euo pipefail

event=$1
input=$(cat)

say() {
  echo "repo plugin: $*" >&2
}

declare -A json_control_escapes=(
  [$'\x01']='\u0001' [$'\x02']='\u0002' [$'\x03']='\u0003' [$'\x04']='\u0004'
  [$'\x05']='\u0005' [$'\x06']='\u0006' [$'\x07']='\u0007' [$'\b']='\b'
  [$'\t']='\t' [$'\n']='\n' [$'\x0b']='\u000b' [$'\f']='\f'
  [$'\r']='\r' [$'\x0e']='\u000e' [$'\x0f']='\u000f' [$'\x10']='\u0010'
  [$'\x11']='\u0011' [$'\x12']='\u0012' [$'\x13']='\u0013' [$'\x14']='\u0014'
  [$'\x15']='\u0015' [$'\x16']='\u0016' [$'\x17']='\u0017' [$'\x18']='\u0018'
  [$'\x19']='\u0019' [$'\x1a']='\u001a' [$'\x1b']='\u001b' [$'\x1c']='\u001c'
  [$'\x1d']='\u001d' [$'\x1e']='\u001e' [$'\x1f']='\u001f'
)

json_string() {
  local text=$1 character
  text=${text//\\/\\\\}
  text=${text//\"/\\\"}
  for character in "${!json_control_escapes[@]}"; do
    text=${text//"$character"/"${json_control_escapes[$character]}"}
  done
  printf '"%s"' "$text"
}

skip() {
  [[ $event != SessionStart ]] || say "no devenv environment to export, because $1"
  why_no_identity=$1 this_run=finished
  exit 0
}

context() {
  printf '{"hookSpecificOutput":{"hookEventName":"%s","additionalContext":%s}}\n' "$event" "$(json_string "$1")"
}

# Claude Code runs a hook with the environment of the session's process, and the lines of an
# agent identity reach Bash commands only. So the process holds an identity only when a command
# of another session started this session.
inherited_git() {
  local server=${GITHUB_SERVER_URL:-https://github.com} count index key value emptied="" asked_first=""
  local helper_key_agent_identity_writes helper_key_this_hook_writes_when_agent_identity_fails=credential.helper
  while [[ $server == */ ]]; do server=${server%/}; done
  helper_key_agent_identity_writes=credential.$server.helper
  # bash evaluates a count in arithmetic as an expression: a word there ends the hook, a subscript
  # runs a command, and digits after a zero are octal. git reads the count in base 10, after
  # spaces, a plus sign and zeros.
  if [[ ${GIT_CONFIG_COUNT-} =~ ^[[:space:]]*[+]?0*([0-9]{1,3})$ ]]; then
    count=${BASH_REMATCH[1]}
    for ((index = 0; index < count; index++)); do
      key=GIT_CONFIG_KEY_$index value=GIT_CONFIG_VALUE_$index
      [[ ${!key-} == "$helper_key_agent_identity_writes" || ${!key-} == "$helper_key_this_hook_writes_when_agent_identity_fails" ]] || continue
      # git empties its list of helpers at an entry without a value and takes the first answer of
      # the helpers after it (gitcredentials(7)). Without such an entry, the helpers of the
      # operator's own configuration come first.
      if [[ -z ${!value-} ]]; then
        emptied=yes asked_first=""
      elif [[ -n $emptied && -z $asked_first ]]; then
        asked_first=${!value}
      fi
    done
  fi
  if [[ $asked_first == '!'*' git-credential --installation '* && ${GIT_AUTHOR_NAME-} == +([A-Za-z0-9-])'[bot]' ]]; then
    echo "app $GIT_AUTHOR_NAME"
  elif [[ $asked_first == '!'*' git-credential' ]]; then
    echo refused
  else
    echo nothing
  fi
}

token_agent_identity_writes_when_it_closes_github=agent-identity-unavailable
token_this_hook_writes_when_agent_identity_fails=agent-identity-failed

# The lines name no server, because the command that knows which server is GitHub is the one that
# failed. Their first line keeps of the held count what starts at its first digit that is no zero,
# which is how git reads the count, as the lines of agent-identity do.
lines_that_shut_git_when_agent_identity_fails() {
  cat <<'EOF'
export GIT_CONFIG_COUNT=${GIT_CONFIG_COUNT+${GIT_CONFIG_COUNT#"${GIT_CONFIG_COUNT%%[1-9]*}"}}
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 0))=credential.helper
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 0))=''
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 1))=credential.helper
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 1))='!agent_identity_failed() { echo quit=1; }; agent_identity_failed git-credential'
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 2))=protocol.ssh.allow
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 2))=never
export GIT_CONFIG_COUNT=$((GIT_CONFIG_COUNT + 3))
EOF
}

inherited_gh() {
  case ${GH_TOKEN-} in
    "$token_agent_identity_writes_when_it_closes_github" | "$token_this_hook_writes_when_agent_identity_fails") echo rejected ;;
    "") echo none ;;
    *) echo other ;;
  esac
}

identity_lines="" message="" why_no_identity="" this_run="ended before it finished"
exit_status_that_claude_code_intends_for_a_hook_that_prints_json=0

# When a signal ends bash, the status at exit is that of the last command, 0 or not, so the status
# cannot tell a run that failed from a run that a signal ended.
set -o errtrace
trap 'this_run="failed with exit status $?"' ERR

tell_the_session_who_acts() {
  local git gh line=""
  [[ $event == SessionStart ]] || return 0
  if [[ $this_run != finished ]]; then
    identity_lines="" message="" why_no_identity="the repo plugin's hook that sets one up $this_run"
  fi
  if [[ -n $identity_lines ]]; then
    line=$message
  else
    git=$(inherited_git)
    gh=$(inherited_gh)
    case "${git%% *} $gh" in
      "app other")
        line="Agent identity: agents in this session act on GitHub as ${git#app }, a GitHub App's bot, and not as the operator. The session inherited that identity from the process that started it, and this session start set up none of its own, because $why_no_identity. git gets its GitHub credentials from that App, and gh uses the GH_TOKEN that the session inherited, which nothing in the session renews, so gh fails once GitHub rejects that token. Tell the operator when it does, and never unset GH_TOKEN, the GIT_CONFIG_ variables or the git author to act as them."
        ;;
      "app rejected")
        line="Agent identity: agents in this session act on GitHub as ${git#app }, a GitHub App's bot, and not as the operator, and their gh cannot reach GitHub. The session inherited that identity from the process that started it, with a GH_TOKEN that GitHub rejects, and this session start set up none of its own, because $why_no_identity. git gets its GitHub credentials from that App. Tell the operator, and never unset GH_TOKEN, the GIT_CONFIG_ variables or the git author to act as them."
        ;;
      "app none")
        line="Agent identity: agents in this session act on GitHub as ${git#app }, a GitHub App's bot, through git only. The session inherited that git identity from the process that started it, with no GH_TOKEN, and this session start set up none of its own, because $why_no_identity. git gets its GitHub credentials from that App. gh gets no token from GH_TOKEN and uses whatever other login it finds, an inherited GITHUB_TOKEN or the one stored on this machine, which may be the operator's. Tell the operator before any gh command, and never unset the GIT_CONFIG_ variables or the git author to act as them."
        ;;
      "refused rejected")
        line="Agent identity: agents cannot reach GitHub in this session. The session inherited a GH_TOKEN that GitHub rejects and a git credential helper that refuses from the process that started it, where a declared App could not serve or the agent-identity command failed, and this session start set up no identity of its own, because $why_no_identity. Tell the operator, and never unset GH_TOKEN or the GIT_CONFIG_ variables to act as them."
        ;;
      "nothing rejected")
        line="Agent identity: gh cannot reach GitHub in this session, and git uses the operator's own credentials. The session inherited a GH_TOKEN that GitHub rejects, and no git identity, from the process that started it, and this session start set up no identity of its own, because $why_no_identity. Tell the operator, and never unset GH_TOKEN to act as them."
        ;;
      "refused other" | "refused none" | "nothing other" | "nothing none") line=$message ;;
    esac
  fi
  [[ -n $line ]] || return 0
  context "$line"
  exit "$exit_status_that_claude_code_intends_for_a_hook_that_prints_json"
}
trap tell_the_session_who_acts EXIT

replace_atomically() {
  local tmp
  mkdir -p "${1%/*}"
  tmp=$(mktemp "$1.XXXXXX")
  printf '%s\n' "$2" >"$tmp"
  mv "$tmp" "$1"
}

# shellcheck disable=SC2016  # expanded where the lines run
climb_to_tree='while [ -n "$lyngon_tree" ] && ! { [ -e "$lyngon_tree/.git" ] && [ -f "$lyngon_tree/devenv.nix" ]; }; do lyngon_tree=${lyngon_tree%/*}; done'
same_process_sources='"source":"(compact|clear)"'
days_unused_before_removal=7

[[ -n ${CLAUDE_PLUGIN_DATA-} ]] || skip "CLAUDE_PLUGIN_DATA is not set"
[[ $input =~ \"session_id\":\"([A-Za-z0-9_-]+)\" ]] || skip "the hook input names no session"
sessions=$CLAUDE_PLUGIN_DATA/sessions
environments=$sessions/${BASH_REMATCH[1]}

if [[ $event == SessionStart ]]; then
  [[ -n ${CLAUDE_ENV_FILE-} ]] || skip "CLAUDE_ENV_FILE is not set"
  [[ $input =~ $same_process_sources ]] || rm -rf "$environments"
  mkdir -p "$sessions"
  find "$sessions" -mindepth 1 -maxdepth 1 -mtime +"$days_unused_before_removal" -exec rm -rf {} +
  quoted=$(printf %q "$environments")
  # shellcheck disable=SC2016  # expanded where the lines run
  env_lines='lyngon_tree=$(pwd -P 2>/dev/null)'$'\n'$climb_to_tree$'\n'"[ ! -f $quoted\"\$lyngon_tree/environment.sh\" ] || . $quoted\"\$lyngon_tree/environment.sh\""$'\n''unset lyngon_tree'
  replace_atomically "$CLAUDE_ENV_FILE" "$env_lines"
fi

lyngon_tree=$(pwd -P)
eval "$climb_to_tree"
tree=$lyngon_tree
[[ -n $tree ]] || skip "no git working tree with a devenv.nix holds $PWD"
command -v devenv >/dev/null || skip "devenv is not on PATH"
file=$environments$tree/environment.sh
cd "$tree"

watch_paths() {
  local file
  for file in .envrc devenv.nix devenv.yaml devenv.lock devenv.local.nix devenv.local.yaml; do
    echo "$tree/$file"
  done
  [[ -f .devenv/input-paths.txt ]] || return 0
  while IFS= read -r file; do
    case $file in
      "$tree"/.devenv/* | "$tree"/.direnv/*) ;;
      "$tree"/*) echo "$file" ;;
    esac
  done <.devenv/input-paths.txt
}

inputs() {
  local paths
  mapfile -t paths < <(watch_paths | sort -u)
  stat -c '%.9Y %n' -- "${paths[@]}" 2>/dev/null || true
}

recorded() {
  local line
  while IFS= read -r line && [[ $line == "# input "* ]]; do
    echo "${line#"# input "}"
  done <"$file"
}

# Runs a `devenv direnv-export` script in a subshell and prints the exported
# variables it added or changed as export statements, which is what direnv
# keeps of it. Written out as is, the script would run its shell hook and
# define its functions before every command.
import_devenv() {
  (
    set +euo pipefail
    local name
    declare -A before=()
    for name in $(compgen -e); do before[$name]=${!name}; done
    eval "$1" >/dev/null 2>&1
    for name in $(compgen -e); do
      case $name in OLDPWD | PWD) continue ;; esac
      [[ -v before[$name] && ${before[$name]} == "${!name}" ]] && continue
      printf 'export %s=%q\n' "$name" "${!name}"
    done
  )
}

signature=$(inputs)
header="# input ${signature//$'\n'/$'\n'# input }"
if [[ $event == PreToolUse && -f $file && $(recorded) == "$signature" ]]; then
  exit 0
fi

# Inherited direnv state claims the environment is loaded already, so direnv
# would export nothing.
unset "${!DIRENV_@}"

how=direnv
if ! command -v direnv >/dev/null; then
  how="devenv, because direnv is not on PATH"
elif [[ ! -f .envrc ]]; then
  how="devenv, because the project has no .envrc"
elif ! grep -qx 'Found RC allowed 0' <<<"$(direnv status 2>/dev/null)"; then
  how="devenv, because direnv has not allowed .envrc"
fi

# direnv's devenv integration exits 0 when the evaluation fails, so evaluate
# first; direnv then reuses devenv's cached evaluation.
if ! script=$(_DEVENV_CALLER=direnv devenv direnv-export 2>/dev/null) ||
  { [[ $how == direnv ]] && ! env=$(direnv export bash 2>/dev/null); }; then
  previous=""
  [[ ! -f $file ]] || previous=$(sed '/^# input /d' "$file")
  replace_atomically "$file" "$header${previous:+$'\n'$previous}"
  say "kept the previous devenv environment of $tree, because the evaluation failed; run devenv shell there to see why"
  if [[ $event == SessionStart ]]; then
    why_no_identity="the devenv evaluation of $tree failed"
    message="Agent identity: agents act on GitHub as you, the operator, because the devenv evaluation failed, so nothing resolved an identity; a new session does once devenv shell works."
  elif [[ -n $previous ]]; then
    context "The devenv evaluation of $tree failed, so Bash commands there keep its previous devenv environment until a devenv file changes. Run devenv shell there to see why."
  else
    context "The devenv evaluation of $tree failed, so Bash commands there run without its devenv environment until a devenv file changes. Run devenv shell there to see why."
  fi
  this_run=finished
  exit 0
fi
[[ $how == direnv ]] || env=$(import_devenv "$script")
replace_atomically "$file" "$header"$'\n'"$env"
say "exported the devenv environment of $tree through $how"
[[ $event == SessionStart ]] || exit 0

why_no_identity="the devenv environment of $tree names no agent-identity command"
identity=$(
  eval "$env" >/dev/null 2>&1
  printf '%s' "${LYNGON_AGENT_IDENTITY-}"
)
if [[ -n $identity ]]; then
  why_no_identity="its agent-identity command resolved none for $tree"
  stderr=$(mktemp)
  if identity_lines=$("$identity" session --root "$tree" 2>"$stderr"); then
    message=$(<"$stderr")
  else
    identity_lines="export GH_TOKEN='$token_this_hook_writes_when_agent_identity_fails'"$'\n'$(lines_that_shut_git_when_agent_identity_fails)
    message="Agent identity: agents cannot reach GitHub in this session, because $identity failed. gh holds a GH_TOKEN that GitHub rejects, and git gets no credentials for any host and opens no ssh connection. Tell the operator, and never unset GH_TOKEN or the GIT_CONFIG_ variables to act as them. A fix takes effect in a new session. The command printed: $(<"$stderr")"
  fi
  rm -f "$stderr"
fi
replace_atomically "$CLAUDE_ENV_FILE" "$env_lines${identity_lines:+$'\n'$identity_lines}"
this_run=finished

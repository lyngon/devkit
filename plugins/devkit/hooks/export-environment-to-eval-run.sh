#!/usr/bin/env bash
# SessionStart hook of the devkit plugin: in an eval run, writes the PATH of
# the session to $CLAUDE_ENV_FILE, which Claude Code runs before every Bash
# command. The session of a run inherits the PATH of the shell that started
# the run, so it holds the tools of the devenv shell, but a command does not
# get it: the harness hides the shell snapshot that would hand it over, and
# on NixOS the shell of a run falls back to the system's PATH. The harness
# sets CLAUDE_CODE_EVAL_CONFINED in the session of a run and nowhere else.
#
# The harness passes no other variable of the devenv shell on, and from a case
# only variables whose names start with EVAL_. So the hook also writes each
# variable EVAL_EXPORT_<NAME> of the session as <NAME>, which is how a case
# gives its commands a variable that a shipped script reads.
#
# EVAL_PREPEND_TO_PATH names a directory inside the project, relative to it,
# that goes in front of that PATH. That is how a case gives its commands a
# stand-in for a tool that would reach outside the run, such as the forge CLI,
# which its scaffold script copies into the working directory.
#
# A run that resumes a history file gets a CLAUDE_ENV_FILE in the directory of
# a new session, while its commands read the files in the directory of the
# session it resumes, which the hook input names (Claude Code 2.1.322 and
# 2.1.325, issue #189).
#
# The sandbox of a run puts a character device at each protected path of the
# working directory that holds no file, such as .bashrc and
# .claude/settings.json. git lists a device as untracked and fails to add it,
# so `git add -A` ends with status 128 in a run (Claude Code 2.1.332, issue
# #297). So the hook also names devices-of-a-run.gitignore to git as its
# excludes file. The numbered GIT_CONFIG_ variables carry it, counted on from
# those that the environment of a command holds already.
#
# The hook prints its lines on stderr and exits 0.
set -euo pipefail

[[ -n ${CLAUDE_CODE_EVAL_CONFINED-} ]] || exit 0

if [[ -z ${CLAUDE_ENV_FILE-} ]]; then
  echo "devkit plugin: no PATH to export, because CLAUDE_ENV_FILE is not set" >&2
  exit 0
fi

input=$(cat)
env_file=$CLAUDE_ENV_FILE
sessions=${env_file%/*/*}
if [[ ${sessions##*/} == session-env && $input =~ \"session_id\":\"([A-Za-z0-9_-]+)\" ]]; then
  env_file=$sessions/${BASH_REMATCH[1]}/${env_file##*/}
  mkdir -p "${env_file%/*}"
fi

path=$PATH
if [[ -n ${EVAL_PREPEND_TO_PATH-} ]]; then
  if [[ $EVAL_PREPEND_TO_PATH =~ ^/|(^|/)\.\.(/|$) ]]; then
    echo "devkit plugin: left out EVAL_PREPEND_TO_PATH, because $EVAL_PREPEND_TO_PATH is no directory inside the project" >&2
  else
    path=${CLAUDE_PROJECT_DIR:-$PWD}/$EVAL_PREPEND_TO_PATH:$path
  fi
fi

devices=$(cd "${BASH_SOURCE[0]%/*}" && pwd)/devices-of-a-run.gitignore

{
  printf 'export PATH=%q\n' "$path"
  # shellcheck disable=SC2016  # the shell of a command expands these, not the hook
  printf 'export "GIT_CONFIG_KEY_${GIT_CONFIG_COUNT:-0}=core.excludesFile"\nexport "GIT_CONFIG_VALUE_${GIT_CONFIG_COUNT:-0}="%q\nexport GIT_CONFIG_COUNT=$((${GIT_CONFIG_COUNT:-0} + 1))\n' "$devices"
  for carrier in "${!EVAL_EXPORT_@}"; do
    name=${carrier#EVAL_EXPORT_}
    if [[ $name =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
      printf 'export %s=%q\n' "$name" "${!carrier}"
    else
      echo "devkit plugin: left out $carrier, because $name is no name of a variable" >&2
    fi
  done
} >"$env_file"
echo "devkit plugin: exported the PATH of the session to the shell commands of this eval run" >&2

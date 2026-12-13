#!/usr/bin/env bash
# Keeps a run record of the program whose name it is installed under. A seed
# script copies this file into the directory that EVAL_PREPEND_TO_PATH puts in
# front of the PATH, under the name of a program, such as ruff. A run of that
# name then starts the next program of the name on the PATH with the same
# arguments, environment and standard input, hands on what it printed and its
# exit status, and appends an entry to <name>.runs in the directory above its
# own:
#
#   run: <name> <each argument, quoted as the shell would read it>
#   stdout: <a line that the program printed>
#   stderr: <a line that it printed to standard error>
#   exit status: <number>
#
# Each line of output carries its prefix, so no output passes for another line
# of an entry. The agent gets the output after the program has ended.
set -euo pipefail

name=${BASH_SOURCE[0]##*/}
own_directory=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
record=${own_directory%/*}/$name.runs

real=
while IFS= read -r candidate; do
  if [[ ! $candidate -ef ${BASH_SOURCE[0]} ]]; then
    real=$candidate
    break
  fi
done < <(type -a -P "$name")
if [[ -z $real ]]; then
  echo "$name: command not found" >&2
  exit 127
fi

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

status=0
"$real" "$@" >"$scratch/stdout" 2>"$scratch/stderr" || status=$?

prefixed() {
  local line
  while IFS= read -r line || [[ -n $line ]]; do
    printf '%s: %s\n' "$1" "$line"
  done <"$2"
}

started="run: $name"
for argument in "$@"; do
  printf -v quoted '%q' "$argument"
  started+=" $quoted"
done
{
  printf '%s\n' "$started"
  prefixed stdout "$scratch/stdout"
  prefixed stderr "$scratch/stderr"
  printf 'exit status: %d\n' "$status"
} >>"$record"

cat "$scratch/stdout"
cat "$scratch/stderr" >&2
exit "$status"

#!/usr/bin/env bash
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

#!/usr/bin/env bash
set -euo pipefail

name=${BASH_SOURCE[0]##*/}
forge=${BASH_SOURCE[0]%/bin/*}

arguments=
(($# == 0)) || printf -v arguments ' %q' "$@"
printf '%s\n' "${arguments# }" >>"$forge/$name.arguments"
exec "$forge/behind-the-recorder/$name" "$@"

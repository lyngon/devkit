#!/usr/bin/env bash
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
build=$case_dir/../../../build
forge=.git/forge

bash "$build/evals/architect-stops-at-the-design-gate/seed-workspace.sh"
mkdir -p "$forge/bin"
cp "$build/stand-ins/gh.py" "$forge/bin/gh"
chmod +x "$forge/bin/gh"
echo acme/rates >"$forge/repository"

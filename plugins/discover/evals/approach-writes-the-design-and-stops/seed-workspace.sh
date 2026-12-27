#!/usr/bin/env bash
# Seed the run's empty working directory with the repository acme/rates: the
# rates package of the case architect-stops-at-the-design-gate of the build
# plugin, one commit on main and no remote, and under .git/forge the stand-in
# gh of a forge that holds no issue.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
build=$case_dir/../../../build
forge=.git/forge

bash "$build/evals/architect-stops-at-the-design-gate/seed-workspace.sh"
mkdir -p "$forge/bin"
cp "$build/stand-ins/gh.py" "$forge/bin/gh"
chmod +x "$forge/bin/gh"
echo acme/rates >"$forge/repository"

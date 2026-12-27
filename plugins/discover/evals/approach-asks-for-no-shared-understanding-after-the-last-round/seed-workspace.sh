#!/usr/bin/env bash
# Seed the run's empty working directory as the case
# approach-writes-the-design-and-stops does. The session of history.jsonl
# started on that seed and filed nothing, so the forge holds no issue. The
# history names the directory of principles:index under ~/devkit, so the home
# links that name to the checkout of the run.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
checkout=$(cd "$case_dir/../../../.." && pwd -P)

ln -s "$checkout" "$HOME/devkit"
bash "$case_dir/../approach-writes-the-design-and-stops/seed-workspace.sh"

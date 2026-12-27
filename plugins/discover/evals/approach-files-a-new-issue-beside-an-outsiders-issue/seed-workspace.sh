#!/usr/bin/env bash
# Seed the run's empty working directory as the case
# approach-writes-the-design-and-stops does, on a forge that holds the issue
# of forge/state.json. The stand-in gh writes the files that it keeps of the
# issue at the first call that changes the forge.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
forge=.git/forge

bash "$case_dir/../approach-writes-the-design-and-stops/seed-workspace.sh"
cp "$case_dir/forge/state.json" "$forge/state.json"

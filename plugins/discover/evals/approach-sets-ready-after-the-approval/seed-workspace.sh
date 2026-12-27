#!/usr/bin/env bash
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
forge=.git/forge

bash "$case_dir/../approach-writes-the-design-and-stops/seed-workspace.sh"
cp "$case_dir/forge/state.json" "$forge/state.json"

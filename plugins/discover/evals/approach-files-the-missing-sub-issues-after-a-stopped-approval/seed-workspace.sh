#!/usr/bin/env bash
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
forge=.git/forge
first_change=001-retry-a-dropped-connection

bash "$case_dir/../approach-writes-the-design-and-stops/seed-workspace.sh"
cp "$case_dir/forge/state.json" "$forge/state.json"
"$forge/bin/gh" issue create --title "$first_change" --type Task --parent 71 \
  --body-file "$case_dir/forge/$first_change.md" >/dev/null

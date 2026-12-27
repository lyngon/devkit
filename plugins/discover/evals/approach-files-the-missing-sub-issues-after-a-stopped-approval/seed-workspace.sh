#!/usr/bin/env bash
# Seed the run's empty working directory as the case
# approach-writes-the-design-and-stops does, on the forge that an approval
# left which stopped after its first call. forge/state.json is the state of
# the stand-in gh when the session of history.jsonl ended: issue 64, and the
# draft parent as issue 71. The seed then files the sub-issue of the first
# change under the parent, as issue 72, without a label and without its
# "blocked by" link to issue 64. The history names the reference of the skill
# under ~/devkit, so the home links that name to the checkout of the run.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
checkout=$(cd "$case_dir/../../../.." && pwd -P)
forge=.git/forge
first_change=001-retry-a-dropped-connection

ln -s "$checkout" "$HOME/devkit"
bash "$case_dir/../approach-writes-the-design-and-stops/seed-workspace.sh"
cp "$case_dir/forge/state.json" "$forge/state.json"
"$forge/bin/gh" issue create --title "$first_change" --type Task --parent 71 \
  --body-file "$case_dir/forge/$first_change.md" >/dev/null

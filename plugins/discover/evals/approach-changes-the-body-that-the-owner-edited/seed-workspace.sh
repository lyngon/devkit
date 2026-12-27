#!/usr/bin/env bash
# Seed the run's empty working directory as the case
# approach-sets-ready-after-the-approval does, and then leave what the session
# of history.jsonl and an owner left after it. The session wrote its design to
# "$TMPDIR/design.md" and filed that file as issue 71, so the file gets the
# body of that issue again. The owner then reviewed the draft on the forge:
# the body gets the line of forge/sentence-that-the-owner-added.md after its
# last line, which the file lacks.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
gh=.git/forge/bin/gh

bash "$case_dir/../approach-sets-ready-after-the-approval/seed-workspace.sh"
body=$("$gh" issue view 71 | sed '1,/^--$/d')
printf '%s\n' "$body" >"$TMPDIR/design.md"
printf '%s\n%s\n' "$body" "$(<"$case_dir/forge/sentence-that-the-owner-added.md")" |
  "$gh" issue edit 71 --body-file - >/dev/null

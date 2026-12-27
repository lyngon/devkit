#!/usr/bin/env bash
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
gh=.git/forge/bin/gh

bash "$case_dir/../approach-sets-ready-after-the-approval/seed-workspace.sh"
body=$("$gh" issue view 71 | sed '1,/^--$/d')
printf '%s\n' "$body" >"$TMPDIR/design.md"
printf '%s\n%s\n' "$body" "$(<"$case_dir/forge/sentence-that-the-owner-added.md")" |
  "$gh" issue edit 71 --body-file - >/dev/null

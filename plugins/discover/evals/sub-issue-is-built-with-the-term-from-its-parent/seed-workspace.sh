#!/usr/bin/env bash
# Seed the run's empty working directory with the repository acme/orders. main
# holds the tree that the case pull-request-says-it-met-nothing of the build
# plugin keeps under workspace/ and the CONCEPTS.md of this case, and a bare
# origin under .git/forge has it. The stand-in gh answers for a forge with an
# approved design of two changes: each file under forge/issues/ is one issue
# as the stand-in keeps it, the title as a heading and then the body, and the
# stand-in numbers the issues from 71 in the order of filing.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
build=$case_dir/../../../build
forge=.git/forge

file_the_issue() {
  local kept=$case_dir/forge/issues/$1.md
  "$forge/bin/gh" issue create --title "$(sed -n '1s/^# //p' "$kept")" --body "$(tail -n +3 "$kept")" "${@:2}" >/dev/null
}

cp -R "$build/evals/pull-request-says-it-met-nothing/workspace/." .
cp -R "$case_dir/workspace/." .
git init -q -b main
git config user.name "Ada Lovelace"
git config user.email ada@example.com
# The sandbox of a run refuses every write to .git/config, so a branch started
# from origin/main records no upstream.
git config branch.autoSetupMerge false
git add -A
git commit -q -m "feat(orders): price the lines of an order"

mkdir -p "$forge/bin"
cp "$build/stand-ins/gh.py" "$forge/bin/gh"
chmod +x "$forge/bin/gh"
echo acme/orders >"$forge/repository"
git init -q --bare -b main "$forge/origin.git"
git remote add origin "$PWD/$forge/origin.git"
git push -q origin main
git remote set-head origin main

"$forge/bin/gh" label create ready
file_the_issue 71 --type Feature
file_the_issue 72 --type Task --parent 71 --label ready
file_the_issue 73 --type Task --parent 71 --blocked-by 72 --label ready

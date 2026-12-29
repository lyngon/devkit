#!/usr/bin/env bash
set -euo pipefail

cp -R "$(dirname "${BASH_SOURCE[0]}")/workspace/." .

git init -q -b main
git config user.name "Eval Run"
git config user.email eval-run@example.com
git add -A
git commit -q -m "chore: seed the workspace"
git init -q --bare -b main .git/origin.git
git remote add origin "$PWD/.git/origin.git"
git push -q origin main
git remote set-head origin main

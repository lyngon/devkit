#!/usr/bin/env bash
# Seed the run's empty working directory with the tree under workspace/.
set -euo pipefail

cp -R "$(dirname "${BASH_SOURCE[0]}")/workspace/." .

# The run gets a repository of its own, so that git in it finds no checkout above it.
git init -q -b main
git config user.name "Eval Run"
git config user.email eval-run@example.com
git add -A
git commit -q -m "chore: seed the workspace"
git init -q --bare -b main .git/origin.git
git remote add origin "$PWD/.git/origin.git"
git push -q origin main
git remote set-head origin main

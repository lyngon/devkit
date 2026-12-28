#!/usr/bin/env bash
# Seed the run's empty working directory with the tree under workspace/, as a
# git repository with one commit on main, so that the log shows a commit of
# the run and the run has a branch to name its scratch files after.
set -euo pipefail

cp -R "$(dirname "${BASH_SOURCE[0]}")/workspace/." .
git init -q -b main
git add -A
git -c user.name=seed -c user.email=seed@example.com commit -q -m "chore: seed the repository"

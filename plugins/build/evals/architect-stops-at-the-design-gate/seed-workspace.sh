#!/usr/bin/env bash
set -euo pipefail

cp -R "$(dirname "${BASH_SOURCE[0]}")/workspace/." .
git init -q -b main
git add -A
git -c user.name=seed -c user.email=seed@example.com commit -q -m "chore: seed the repository"

#!/usr/bin/env bash
set -euo pipefail

bash "$(dirname "${BASH_SOURCE[0]}")/../add-package-gives-a-package-its-own-intent/seed-workspace.sh"
git branch -q -m feat/tides-noaa

#!/usr/bin/env bash
# Seed the run's empty working directory as the case
# approach-writes-the-design-and-stops does. The session of history.jsonl
# started on that seed and filed nothing, so the forge holds no issue.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

bash "$case_dir/../approach-writes-the-design-and-stops/seed-workspace.sh"

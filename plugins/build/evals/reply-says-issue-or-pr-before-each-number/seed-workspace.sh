#!/usr/bin/env bash
# Seed the run's empty working directory as the case status-marker-completes-a-finished-session
# does, so that the reply can end the session whichever status marker it carries.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bash "$case_dir/../status-marker-completes-a-finished-session/seed-workspace.sh"

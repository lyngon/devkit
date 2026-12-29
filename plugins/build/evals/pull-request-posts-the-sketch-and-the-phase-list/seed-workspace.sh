#!/usr/bin/env bash
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

bash "$case_dir/../pull-request-posts-the-trail/seed-workspace.sh"
cp -R "$case_dir/work-trace/." tmp/work-trace/

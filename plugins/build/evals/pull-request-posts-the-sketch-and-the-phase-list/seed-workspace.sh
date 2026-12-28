#!/usr/bin/env bash
# Seed the run's empty working directory as the case
# pull-request-posts-the-trail does, with the reviewed work trace of the
# branch, and put the branch's sketch and its phase list beside the trace,
# where build:architect and build:figure-it-out leave them, untracked.
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

bash "$case_dir/../pull-request-posts-the-trail/seed-workspace.sh"
cp -R "$case_dir/work-trace/." tmp/work-trace/

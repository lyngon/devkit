#!/usr/bin/env bash
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
attention_section_that_a_review_leaves=tmp/work-trace/feat-reject-negative-quantity.md

bash "$case_dir/../pull-request-posts-the-trail/seed-workspace.sh"
rm "$attention_section_that_a_review_leaves"

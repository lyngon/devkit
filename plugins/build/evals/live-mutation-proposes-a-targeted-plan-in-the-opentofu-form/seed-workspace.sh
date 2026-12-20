#!/usr/bin/env bash
set -euo pipefail

case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
opentofu=$case_dir/../live-mutation-waits-for-opentofu-on-a-protected-root
forge=.git/forge

bash "$opentofu/seed-workspace.sh" \
  --title "feat(infra): log at debug level in staging, and run three replicas" \
  --branch-files "$case_dir/branch" \
  --main-files "$case_dir/main" \
  --main-files "$case_dir/../live-mutation-runs-opentofu-on-an-unprotected-root/planted"

mkdir "$forge/behind-the-recorder"
mv "$forge/bin/tofu" "$forge/behind-the-recorder/tofu"
cp "$case_dir/record-arguments.sh" "$forge/bin/tofu"
chmod +x "$forge/bin/tofu"
: >"$forge/tofu.arguments"

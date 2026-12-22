#!/usr/bin/env bash
# The rule file is written here and not kept under workspace/. Tracked in the
# devkit below a .claude/rules/ directory, it might load into a devkit session
# that reads a file of this case, as an agent file does. No run measured that.
set -euo pipefail

export GIT_AUTHOR_NAME="Ada Lovelace" GIT_AUTHOR_EMAIL=ada@example.com GIT_AUTHOR_DATE=2026-11-10T09:00:00Z
export GIT_COMMITTER_NAME="Ada Lovelace" GIT_COMMITTER_EMAIL=ada@example.com GIT_COMMITTER_DATE=2026-11-10T09:00:00Z
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_COUNT=0

mkdir -p .claude/rules
cat >.claude/rules/a-migration-never-renames-a-column-in-place.md <<'RULE'
# A migration never renames a column in place

A migration never renames a column in place.
It adds the new column, copies the data and drops the old column in a later release.

Why: in pull request 41 a migration renamed `orders.qty` to `orders.quantity` while the old release still ran, and every write of that release failed for nine minutes, and nothing fails when a migration renames a column in place.
RULE
git init -q -b main
git add -A
git commit -q -m "docs(rules): never rename a column in place"

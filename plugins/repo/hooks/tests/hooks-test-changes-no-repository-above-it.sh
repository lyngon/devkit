#!/usr/bin/env bash
set -euo pipefail

if (($# != 1)); then
  echo "usage: hooks-test-changes-no-repository-above-it.sh <the PATH that holds the script tools>" >&2
  exit 2
fi
script_tools=$1
hooks_test=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/hooks.sh
tmp=$(mktemp -d)
tmp=$(cd "$tmp" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
failures=0

check() {
  local label=$1
  shift
  if "$@"; then
    echo "ok: $label"
  else
    echo "FAIL: $label"
    failures=$((failures + 1))
  fi
}

equals() {
  [[ "$1" == "$2" ]] || {
    echo "  expected: $2"
    echo "  actual:   $1"
    return 1
  }
}

commit() {
  git -C "$1" -c user.name=test -c user.email=test@example.com -c commit.gpgsign=false commit -q --allow-empty -m "$2"
}

origin=$tmp/origin.git
clone=$tmp/clone
worktree=$clone/.claude/worktrees/session
git init -q --bare -b main "$origin"
git init -q -b main "$tmp/other"
git -C "$tmp/other" remote add origin "$origin"
commit "$tmp/other" "the commit that the clone fetched"
git -C "$tmp/other" push -q origin main
git clone -q "$origin" "$clone"
git -C "$clone" branch sits-at-origin-main
git -C "$clone" worktree add -q -b worktree-session "$worktree"
commit "$tmp/other" "a commit that the clone has not fetched"
git -C "$tmp/other" push -q origin main
echo "/a-rule-of-the-clone" >"$clone/.git/info/exclude"
temporary_directories=$worktree/tmp
mkdir "$temporary_directories"

code=0
said=$(TMPDIR=$temporary_directories "$hooks_test" "$script_tools" 2>&1) || code=$?
said=${said/"$temporary_directories"\/tmp.??????????/"$temporary_directories/tmp.<ten characters>"}

check "the hooks test with a TMPDIR in a linked worktree: exits 1 with one line that names its temporary directory, the worktree and a TMPDIR that works" \
  equals "$code|$said" "1|repo hooks tests: the temporary directory $temporary_directories/tmp.<ten characters> lies in the working tree $worktree, in whose repository the hooks under test would fetch, delete branches and write info/exclude; run the test with a TMPDIR outside every repository"
check "the clone of that worktree keeps the branch that sits at its origin/main" \
  equals "$(git -C "$clone" for-each-ref --format='%(refname:lstrip=2)' refs/heads | tr '\n' ' ')" "main sits-at-origin-main worktree-session "
check "the clone's origin/main stays at the commit that the clone fetched" \
  equals "$(git -C "$clone" log -1 --format=%s refs/remotes/origin/main)" "the commit that the clone fetched"
check "the clone's info/exclude stays as it was" \
  equals "$(<"$clone/.git/info/exclude")" "/a-rule-of-the-clone"
check "the hooks test leaves nothing where it made its temporary directory" \
  equals "$(ls -A "$temporary_directories")" ""

if ((failures > 0)); then
  echo "hooks-test-changes-no-repository-above-it tests: $failures failure(s)" >&2
  exit 1
fi
echo "hooks-test-changes-no-repository-above-it tests: ok"

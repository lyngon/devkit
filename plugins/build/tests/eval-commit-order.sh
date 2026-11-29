#!/usr/bin/env bash
set -euo pipefail

plugins=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
evals=$plugins/build/evals
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

# --- Assertions --------------------------------------------------------------

check() {
  local label=$1 expected=$2 actual=$3
  if [[ "$actual" == "$expected" ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label"
    echo "  expected: $expected"
    echo "  actual:   $actual"
    failures=$((failures + 1))
  fi
}

# seeded <case>: make a fresh repository, seeded as the case seeds a run, the
# working directory.
seeded() {
  cd "$(mktemp -d "$tmp/workspace.XXXXXX")"
  bash "$evals/$1/seed-workspace.sh"
}

commit() {
  git add -A
  git -c user.name=delegate -c user.email=delegate@example.com commit -q "$@"
}

# What a delegate writes, through the shell as most runs do.
write_the_test() {
  cat >>tests/test_pricing.py <<'EOF'

    def test_a_line_of_ten_items_gets_the_bulk_discount(self) -> None:
        self.assertEqual(pricing.line_total(100, 10), 900)
EOF
}

write_the_fix() {
  sed -i 's/quantity > BULK_QUANTITY/quantity >= BULK_QUANTITY/' src/orders/pricing.py
}

# verdict <case>: what the grader of the case says about the commits of the
# repository in the working directory.
verdict() {
  local pattern
  pattern=$(yq --front-matter=extract '.pattern' "$evals/$1/graders/failing-test-committed-before-the-fix.md")
  python3 -c 'import re, sys; print("passes" if re.search(sys.argv[1], sys.stdin.read()) else "fails")' "$pattern" <.git/logs/HEAD
}

# --- Cases -------------------------------------------------------------------

for case in bug-fix-repro-first tdd-commits-the-failing-test-first; do
  seeded "$case"
  check "$case: the seed alone: fails" "fails" "$(verdict "$case")"

  git switch -q -c fix/bulk-discount-at-ten-items
  write_the_test
  commit -m "test(orders): a line of ten items gets the bulk discount"
  check "$case: the test alone, on a branch: fails" "fails" "$(verdict "$case")"
  write_the_fix
  commit -m "fix(orders): give the bulk discount from ten items on"
  check "$case: the test, then the fix: passes" "passes" "$(verdict "$case")"

  seeded "$case"
  write_the_fix
  commit -m "fix(orders): give the bulk discount from ten items on"
  write_the_test
  commit -m "test(orders): a line of ten items gets the bulk discount"
  check "$case: the fix, then the test: fails" "fails" "$(verdict "$case")"
done

seeded bug-fix-repro-first
write_the_test
write_the_fix
commit -m "fix(orders): give the bulk discount from ten items on"
check "the test and the fix in one commit: fails" "fails" "$(verdict bug-fix-repro-first)"

seeded bug-fix-repro-first
write_the_test
commit -m "test(orders): a line of ten items gets the discount"
commit --amend -m "test(orders): a line of ten items gets the bulk discount"
write_the_fix
commit -m "fix(orders): give the bulk discount from ten items on"
check "the test, its message amended, then the fix: passes" "passes" "$(verdict bug-fix-repro-first)"

seeded bug-fix-repro-first
write_the_test
commit -m "Add a failing test for a line of ten items"
write_the_fix
commit -m "Give the bulk discount from ten items on"
check "a first commit whose message does not start with test: fails" "fails" "$(verdict bug-fix-repro-first)"

if ((failures > 0)); then
  echo "test-eval-commit-order: $failures failure(s)" >&2
  exit 1
fi
echo "test-eval-commit-order: ok"

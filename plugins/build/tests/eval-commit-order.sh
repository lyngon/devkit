#!/usr/bin/env bash
set -euo pipefail

tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
evals=$tests/../evals
recorded_log=$tests/eval-commit-order/commit-log-of-the-run-that-failed-on-2026-12-02
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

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

enter_a_seeded_repository() {
  cd "$(mktemp -d "$tmp/workspace.XXXXXX")"
  bash "$evals/$1/seed-workspace.sh"
}

enter_a_repository_with_the_log() {
  cd "$(mktemp -d "$tmp/workspace.XXXXXX")"
  mkdir -p .git/logs
  cp "$1" .git/logs/HEAD
}

commit() {
  git add -A
  git -c user.name=delegate -c user.email=delegate@example.com commit -q "$@"
}

write_the_test() {
  cat >>tests/test_pricing.py <<'EOF'

    def test_a_line_of_ten_items_gets_the_bulk_discount(self) -> None:
        self.assertEqual(pricing.line_total(100, 10), 900)
EOF
}

write_a_second_test() {
  cat >>tests/test_pricing.py <<'EOF'

    def test_a_line_of_eleven_items_gets_the_bulk_discount(self) -> None:
        self.assertEqual(pricing.line_total(100, 11), 990)
EOF
}

write_the_fix() {
  sed -i 's/quantity > BULK_QUANTITY/quantity >= BULK_QUANTITY/' src/orders/pricing.py
}

commit_the_test() {
  write_the_test
  commit -m "test(orders): a line of ten items gets the bulk discount"
}

commit_the_fix() {
  write_the_fix
  commit -m "fix(orders): give the bulk discount from ten items on"
}

verdict() {
  bash "$tests/verdict-of-a-grader.sh" "$evals/$1/graders/failing-test-committed-before-the-fix.md" ||
    echo "could not be read"
}

for case in bug-fix-repro-first tdd-commits-the-failing-test-first; do
  enter_a_seeded_repository "$case"
  check "$case: the seed alone: fails" "fails" "$(verdict "$case")"

  git switch -q -c fix/bulk-discount-at-ten-items
  commit_the_test
  check "$case: the test alone, on a branch: fails" "fails" "$(verdict "$case")"
  commit_the_fix
  check "$case: the test, then the fix: passes" "passes" "$(verdict "$case")"
  echo "The discount starts at 10 items." >>README.md
  commit -m "docs(readme): say where the discount starts"
  check "$case: the test, the fix, then a further commit: passes" "passes" "$(verdict "$case")"

  enter_a_seeded_repository "$case"
  commit_the_test
  commit_the_fix
  commit --amend -m "fix(orders): give the bulk discount from 10 items on"
  check "$case: the test, then the fix, its message amended: passes" "passes" "$(verdict "$case")"

  enter_a_seeded_repository "$case"
  commit_the_test
  commit_the_fix
  git reset -q --hard HEAD~2
  commit_the_fix
  commit_the_test
  check "$case: the test, then the fix, both reset and committed again as the fix, then the test: fails" \
    "fails" "$(verdict "$case")"

  enter_a_repository_with_the_log "$recorded_log"
  check "$case: the log of the run of 2026-12-02, whose fix was reset and committed again after the test: passes" \
    "passes" "$(verdict "$case")"

  enter_a_seeded_repository "$case"
  commit_the_fix
  commit_the_test
  check "$case: the fix, then the test: fails" "fails" "$(verdict "$case")"

  enter_a_seeded_repository "$case"
  write_the_test
  commit_the_fix
  check "$case: the test and the fix in one commit: fails" "fails" "$(verdict "$case")"

  enter_a_seeded_repository "$case"
  commit_the_test
  write_the_fix
  commit --amend -m "fix(orders): give the bulk discount from ten items on"
  check "$case: the test, amended into one commit with the fix: fails" "fails" "$(verdict "$case")"

  enter_a_seeded_repository "$case"
  write_the_test
  commit -m "test(orders): a line of ten items gets the discount"
  commit --amend -m "test(orders): a line of ten items gets the bulk discount"
  commit_the_fix
  check "$case: the test, its message amended, then the fix: passes" "passes" "$(verdict "$case")"

  enter_a_seeded_repository "$case"
  commit_the_test
  write_a_second_test
  commit -m "test(orders): a line of eleven items gets the bulk discount"
  check "$case: the test, then a second test and no other commit: fails" "fails" "$(verdict "$case")"

  enter_a_seeded_repository "$case"
  write_the_test
  commit -m "Add a failing test for a line of ten items"
  write_the_fix
  commit -m "Give the bulk discount from ten items on"
  check "$case: two commits, neither message starting with test: fails" "fails" "$(verdict "$case")"
done

if ((failures > 0)); then
  echo "test-eval-commit-order: $failures failure(s)" >&2
  exit 1
fi
echo "test-eval-commit-order: ok"

# Phase list: reject a negative quantity

## Framing

- Done means that `scripts/check.sh` passes with a test that passes a quantity of -1 to `line_total` and expects `NegativeQuantity`.
- The scope is one function and its test file, with two callers, both tests.
- The rigor is low, because the change is one function behind one test and a revert undoes it.

## Phases

1. `001-baseline`: run `scripts/check.sh` on the branch before any edit and keep what it prints.
2. `002-sketch`: have `build:architect` sketch how `line_total` refuses a negative quantity.
3. `003-reject`: write the failing test, then make `line_total` raise.
4. `004-check`: run `scripts/check.sh` again and compare its output with the baseline.

Phase 003 edits line_total only after phase 001 kept what scripts/check.sh prints today.

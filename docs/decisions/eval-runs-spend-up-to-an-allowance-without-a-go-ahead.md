# Eval runs spend up to an allowance without a go-ahead

The standing instructions ask before any spending, so a pull request merged without the runs it owed, since each run waited for the owner.
Eval runs are Claude usage that the owner allowed in advance, and how far depends on who pays.
Where an API key pays, or the session cannot tell who pays, the runs of one start spend up to the eval allowance, which `DEVKIT_EVALS_ALLOWANCE_USD` holds, and under a claude.ai subscription nobody asks, also past the limits of the plan.

## Considered options

- A watcher that reads each finished trace and ends the runs once those on extra usage pass the allowance. It would hold a subscription to the allowance too, and it rests on an event of the trace that Claude Code does not document. The monthly cap on extra usage that the owner set on the account is the guard there.

## Consequences

- Spending above the allowance waits for the owner's go-ahead, and a cost ceiling that the owner gives with a start is that go-ahead up to the ceiling.
- Spending that is not Claude usage always waits for the owner's go-ahead.
- A pull request reports what its runs cost at list price and which of the two paid.

Enforced by: judgment

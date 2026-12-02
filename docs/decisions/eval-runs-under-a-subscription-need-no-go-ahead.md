# Eval runs under a subscription need no go-ahead

The standing instructions ask before any spending, so a pull request merged without the runs it owed, since each run waited for the owner.
Eval runs are Claude usage that the owner allowed in advance: under a claude.ai subscription a session starts the runs that its change owes without asking, also past the limits of the plan, because the monthly cap on extra usage that the owner set on the account is the guard.
Where an API key pays, the session gives the start a cost ceiling of 10 USD and asks before it spends more.

## Considered options

- A detection of who pays in `compare-evals`, with an allowance from an environment variable. Development of the devkit runs on subscriptions, so it would serve a payer that does not exist.
- A watcher that ends the runs once those on extra usage pass an amount, or a report of that usage. Both rest on an event of the trace that Claude Code does not document.

## Consequences

- An `ANTHROPIC_API_KEY` in the environment pays for a run in place of the subscription login, and the run says nothing about it.
- A cost ceiling that the owner gives with a start is the go-ahead up to that ceiling.
- Spending that is not Claude usage always waits for the owner's go-ahead.
- A pull request reports what its runs cost at list price.

Enforced by: judgment

# Eval runs need no go-ahead below the ceiling of their start

The standing instructions ask before any spending, so a pull request merged without the runs it owed, since each run waited for the owner.
Eval runs are Claude usage that the owner allowed in advance, up to the cost ceiling of each start: every start of `compare-evals` has one, 25 USD at list price unless the start names another, and a session starts the runs that its change owes without asking.
When a ceiling is hit, the session shows what ran and asks, and a change whose estimate is above the default names its own ceiling in its issue, which counts once the owner has approved the issue.

## Considered options

- No ceiling under a subscription, with the monthly cap on extra usage of the account as the guard. The cap shows after the usage is spent, and most work has no estimate that could warn before.
- A detection of who pays, with an allowance from an environment variable. Development of the devkit runs on subscriptions, and the one case that costs money unseen is refused by the name of its variable.
- A watcher that ends the runs once those on extra usage pass an amount, or a report of that usage. Both rest on an event of the trace that Claude Code does not document.

## Consequences

- The ceiling counts list price, so under a subscription it bounds real cost only indirectly, and it bounds one start, not the number of starts.
- An `ANTHROPIC_API_KEY` in the environment pays for a run in place of the subscription login, and the run says nothing about it. So a start with that variable set names its own ceiling, and the default does not count.
- A cost ceiling that the owner gives with a start is the go-ahead up to that ceiling.
- Spending that is not Claude usage always waits for the owner's go-ahead.
- A pull request reports what its runs cost at list price.

Enforced by: compare-evals and judgment

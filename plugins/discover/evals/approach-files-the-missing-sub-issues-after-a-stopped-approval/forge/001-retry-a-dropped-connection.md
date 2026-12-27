Issue #71 is the parent of this change and holds the decisions, the terms, what was rejected and what is known.

## Goal

A fetch that ends in a dropped connection is attempted again, up to three attempts in all, with no wait between them.

## Done when

- A test with a fake provider that drops the first two requests and answers the third shows the fetch returning the rate after exactly 3 requests.
- A test that drops all three requests shows the fetch raising the connection error after exactly 3 requests.
- A test with one drop and then an answer shows exactly 2 requests.
- A test for each of a timeout, an HTTP error status, an unparsable body and a missing rate shows exactly 1 request.
- A test fails if anything sleeps between attempts.
- The tests use the standard library only, and run with `python -m unittest`.
- `git diff main -- pyproject.toml` shows no dependency added.
- The change writes the terms Attempt, Retry and Dropped connection and their three relationships into `CONCEPTS.md`, and the decision record `docs/decisions/retries-have-no-wait.md`, with the text under Terms and Decisions of issue #71.

## Constraints

- Waits for #64, because the retry wraps the shared HTTP session that #64 introduces.
- The command line does not change.

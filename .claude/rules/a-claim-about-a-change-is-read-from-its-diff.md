# A claim about a change is read from its diff

A sentence in a pull request body about what the change touches, leaves out or cannot affect is checked against the diff of the pushed head before it is written.
What the diff was not read for is listed under "Not verified".

Why: pull request 202 said that nothing was unverified beside a claim that it had inferred, and pull request 318 said that it touched no sentence of three eval cases that did not run while it edited one, and nothing fails when a body says more than its diff shows.

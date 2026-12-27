# A design is an issue, never a file in the tree

A design file under `docs/plans/` had to reach the default branch before a new session could read it, which put decision records there before their code, and nothing failed when the change that finished the work left the file behind.
`discover:approach` files a design as an issue, and the change that builds the issue writes its terms and its decision records.

## Considered options

- A design file that a design-only pull request merges.
  The owner then reviews the design twice, once in the conversation and once in the pull request.
- One issue with a list of steps for a design of several changes.
  Every building session would edit one shared body, a closing keyword in any pull request would close the whole design, and a step cannot be claimed with a linked branch.

Enforced by: the eval case `approach-writes-the-design-and-stops` for `discover:approach`, and judgment

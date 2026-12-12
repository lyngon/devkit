# An agent that an agent started stays an agent

A session that a command of another session starts inherits that session's identity variables: the git author, the credential helper among the `GIT_CONFIG_` variables, and `GH_TOKEN`.
Where its own start sets up no identity, the session keeps them, because an agent that an agent started never becomes the operator.
Its agents then act as the App of the session that started it, or cannot reach GitHub when that session could not.
When the session loads the `repo` plugin, its "Agent identity:" line names the bot, or says what cannot reach GitHub under a `GH_TOKEN` that GitHub rejects.

## Considered options

- A session start that sets up no identity removes the identity variables that the session inherited: rejected, because the agents of a session that an agent started would then act as the operator.

## Consequences

- Such a session acts as the App also in a repository that turned agent identity off, where a session that the operator starts acts as the operator.
- Its `gh` keeps the inherited token, which nothing renews, so `gh` fails once that token expires, while git keeps getting credentials from the App.
- Its commits get the operator's `Co-authored-by` trailer only where the repository's baseline commit hook runs.
- A session that does not load the `repo` plugin gets no line about what it inherited, and its commands act the same.

Enforced by: test-repo-hooks, test-agent-identity and judgment

# The hook says who acts when a session start writes no identity

Design for issue 323 of `lyngon/devkit`.
`build:pull-request` removes this file when the change is handed over.

## Problem

A session start that writes no identity line leaves the session's commands with the identity that the session's process already holds.
Two programs each assume that this is the operator.
`operator_identity` in `devenv/agent-identity.py` says so for three reasons, and the hook `plugins/repo/hooks/export-environment.sh` says so itself after a failed devenv evaluation.
Six more paths of the hook end without a word.

The assumption is false in a session that a Bash command of another session started.
Its process inherits that session's variables.
Five real nested sessions showed it on 2026-12-09, each without a login and for 0 USD, with the plugins at commit `2cfc871` on Claude Code 2.1.336:

| The nested session started in | Its context said | A shell with its environment lines |
| --- | --- | --- |
| A clone whose origin is not on GitHub | "act on GitHub as you, the operator" | commits as the App's bot, gets the App's token from `git credential fill` |
| A clone whose `devenv.nix` does not evaluate | "act on GitHub as you, the operator" | the same |
| A repository without `devenv.nix` | nothing | the same |
| A clone whose origin is not on GitHub, started from a shell with a closed door's lines | "act on GitHub as you, the operator" | holds the `GH_TOKEN` that GitHub rejects, and `gh` cannot log in |
| A clone, with an `agent-identity` that fails | "agents cannot reach GitHub" | `gh` is closed, git still gets the App's token |

The last row is issue 336 and stays as it is here.

The shape must honour these constraints:

- The owner settled on 2026-12-09 that an agent that an agent started stays an agent. The inherited variables stay, and only the message changes.
- A session that the operator starts gets today's context word for word on every path, the silent paths included.
- A start that resolves an App of its own, or that closes the door itself, is unchanged.
- The plugin is installed per user and the baseline is pinned per repository. A hook of one version meets programs of other versions, so the lines and the message that `agent-identity session` prints are a wire format.
- A hook run has bash and coreutils. It has no Python and no jq.

## Usage (caller's view)

The first caller is the agent of a nested session.
It reads one line of context that names who its commands act as:

```text
Agent identity: agents in this session act on GitHub as acme-developer[bot], a GitHub App's bot, and not as the operator. The session inherited that identity from the process that started it, and this session start set up none of its own, because no git working tree with a devenv.nix holds /home/ada/scratch. git gets its GitHub credentials from that App, and gh uses the GH_TOKEN that the session inherited, which nothing in the session renews, so gh fails once GitHub rejects that token. Tell the operator when it does, and never unset GH_TOKEN, the GIT_CONFIG_ variables or the git author to act as them.
```

Under an inherited closed door the line reads:

```text
Agent identity: agents cannot reach GitHub in this session. The session inherited a GH_TOKEN that GitHub rejects and a git credential helper that refuses from the process that started it, where a declared App could not serve, and this session start set up no identity of its own, because its agent-identity command resolved none for /home/ada/widgets. Tell the operator, and never unset GH_TOKEN or the GIT_CONFIG_ variables to act as them.
```

The second caller is the hook's own code.
Every place where a session start ends without an identity line calls one function.
It passes why the start wrote none, and what the context says when the process inherited nothing:

```bash
# Inside skip(), at a session start. Silent when the process inherited nothing.
start_without_identity "$1" ""

# After a failed evaluation. Today's sentence stays the fallback, word for word.
start_without_identity "the devenv evaluation of $tree failed" \
  "Agent identity: agents act on GitHub as you, the operator, because the devenv evaluation failed, so nothing resolved an identity; a new session does once devenv shell works."

# At the end. The program's message stays the fallback, unread.
if [[ -z $identity_lines ]]; then
  start_without_identity "$why_none" "$message"
elif [[ -n $message ]]; then
  context "$message"
fi
```

The third caller is a person who runs the example of `devenv/agent-identity.md` in their own shell.
Nothing changes for them.

## Shape

### Data

Nothing is stored.
The hook derives two facts at each session start from variables that git and gh already read.
The review of the first implementation showed that they vary apart, so one value cannot hold them:

```text
Inherited = { git: nothing | app <bot login> | refused
            , gh:  rejected | other }
```

- git `app <bot login>`. `GIT_AUTHOR_NAME` has GitHub's form for an App's bot, `<slug>[bot]`, and the helper that git asks first for the GitHub server is `!<command> git-credential --installation ...`.
- git `refused`. That helper is `!<command> git-credential` without options.
- git `nothing`. Everything else: no helper for the GitHub server among the `GIT_CONFIG_` entries, a helper of another tool, an App's helper under an author that is no bot, a `GIT_CONFIG_COUNT` that is no number.
- gh `rejected`. `GH_TOKEN` is one of the two values that only the agent identity writes: `agent-identity-unavailable` from the program, and `agent-identity-failed` from the hook's own failure path.
- gh `other`. Any other `GH_TOKEN`, and none.

The key of the helper is `credential.<server>.helper`, where the server is `GITHUB_SERVER_URL` without its trailing slashes, or `https://github.com`.
The program builds the key with `rstrip("/")`, and the hook strips every trailing slash as well.
git empties its helper list at an entry with an empty value, then asks the helpers after it in order and stops at the first answer.
So the hook reads the first entry for the key after the last empty one, and reads no helper where the variables hold no empty entry for the key, because git then asks the helpers of the operator's own configuration first.

The two facts choose the context:

| git | gh | The context of a start that wrote no identity line |
| --- | --- | --- |
| `app` | other | the App line |
| `app` | rejected | the App line with a closed `gh` |
| `refused` | rejected | the closed-door line |
| `nothing` | rejected | the line of a closed `gh` alone |
| `refused` or `nothing` | other | what a session of the operator gets, word for word |

The App line with a closed `gh`:

```text
Agent identity: agents in this session act on GitHub as acme-developer[bot], a GitHub App's bot, and not as the operator, and their gh cannot reach GitHub. The session inherited that identity from the process that started it, with a GH_TOKEN that GitHub rejects, and this session start set up none of its own, because {why}. git gets its GitHub credentials from that App. Tell the operator, and never unset GH_TOKEN, the GIT_CONFIG_ variables or the git author to act as them.
```

The line of a closed `gh` alone:

```text
Agent identity: gh cannot reach GitHub in this session. The session inherited a GH_TOKEN that GitHub rejects, and no git identity, from the process that started it, and this session start set up no identity of its own, because {why}. Tell the operator, and never unset GH_TOKEN to act as them.
```

Which programs leave each row in a process:

- `app` and other: a command of a session with an acting App.
- `app` and rejected: the same command at a moment when its token line could not mint, which prints `agent-identity-unavailable`, or a command of a session under an App whose own start ran a failing `agent-identity`.
- `refused` and rejected: a command of a session with a closed door.
- `nothing` and rejected: a command of a session that the operator started and whose `agent-identity` failed. git acts as the operator there, which is issue 336, and the line says only what the hook read.
- A process with an App's git variables and no `GH_TOKEN`, or the operator's own, gets the App line, whose sentence on `gh` is then false. No program in the tree leaves that state, and an agent reaches it only by unsetting `GH_TOKEN` against its instructions, so nothing is built for it.

The App's display name is in no variable, so the line names the bot login, which is the name on the commits and pull requests.

### Signatures

The hook gets one reader for each fact and one chooser.
The names are the implementer's.
Each reader runs no command and cannot end the hook, also under `set -e` with a `GIT_CONFIG_COUNT` such as `08`.
The chooser is `start_without_identity`, with the two arguments it has: why the start wrote no line, and what the context says when the table's last row applies.

`skip` keeps its signature and calls `start_without_identity "$1" ""` at a session start.

### The owner of the rule

The hook owns one rule.
When a session start wrote no identity line, the context says who the process already acts as.
The rule keys on structure, the missing lines and the inherited variables, and never on a sentence.

- The hook is the only code that runs on every path, so one plugin update fixes every repository at every baseline pin.
- A new path that ends through `skip`, and a new return of the program without lines, get the rule without their author knowing it.
- The program's operator sentence stays what a session of the operator gets. Under an inherited identity the hook does not pass it on.
- The lines of an acting App and of a closed door become a format that the hook reads. Checks in `devenv/tests/agent-identity.sh` run the program's real lines through the real hook, so a change of the lines that the hook cannot follow fails `devenv test`. The stand-in lines in `plugins/repo/hooks/tests/hooks.sh` keep the format of the baselines already pinned in repositories.

### Coverage

| Path of a session start | Covered | Why it wrote no line, as the context says it |
| --- | --- | --- |
| The five exits through `skip` | yes | the reason that `skip` already gets |
| The devenv evaluation fails | yes | the devenv evaluation of `<tree>` failed |
| The environment names no identity command | yes | the devenv environment of `<tree>` names no agent-identity command |
| The command prints no line (option off, origin elsewhere, no App declared) | yes | its agent-identity command resolved none for `<tree>` |
| The command fails | no, issue 336 | |
| The command resolves an App or closes the door | unchanged | |

### Checks

Each check in `plugins/repo/hooks/tests/hooks.sh` compares the whole context.

- With `run_hook` and stand-in inherited variables: one check for each route through the code under an inherited App (the command prints no line, a failed evaluation, an environment without a command, no `devenv.nix`), and one check for each other row of the table.
- Checks that pass before and after and pin what must not change: the program's operator message passes through word for word without inherited variables, and a start that writes lines keeps the command's message under an inherited App.
- One check for each clause of the two readers, so that removing or loosening the clause fails a check: the bot form of the author (an App's helper under a person's author, and under an author with a quote and a space before `[bot]`), the words `--installation`, the empty entry before the helper, the first helper after it where a second follows, the key of the server with two trailing slashes, each of the two rejected values, and a `GIT_CONFIG_COUNT` of `08`, at which the hook exits 0 with the operator's context.
- In `devenv/tests/agent-identity.sh`: the real lines of an acting App and the real lines of a closed door, read into a process that then runs the real hook. These two checks pin the format alone, so each asserts the clause that tells its row apart ("act on GitHub as acme-developer[bot]", "agents cannot reach GitHub in this session") and leaves the whole sentences to `hooks.sh`.

The lead removes each clause of the readers once and runs `hooks.sh`, and a mutant that stays green is a missing check.

### Pages

Every page that describes who a session acts as is read whole against the new behaviour:
`devenv/agent-identity.md`, the decision record `docs/decisions/an-agent-acts-on-github-as-an-app-its-operators-machine-holds.md`, the option description in `devenv/devenv.nix`, `plugins/repo/README.md`, the nested-session example in `README.md`, and the docstrings of `devenv/agent-identity.py`.
The owner's decision of 2026-12-09 is a decision of its own, so it gets a record of its own, named after its sentence and without a date, and the record on the App keeps one decision.
A sentence about the nested session's line names its condition: the nested session loads the `repo` plugin.
The how-to says that its example command answers for a session that the operator starts.

## Synthesis decision

Two candidates ran on the same model as the lead, because the harness offers no other model as strong.
Candidate 1 started from "the hook owns it", candidate 2 from "the program owns it".

Candidate 1 is the base.
The lead first picked candidate 2, which fixes the assumption inside `operator_identity`, keeps each path's reason and keeps the command truthful when run by hand.
The judge scored candidate 1 at 26 of 30 and candidate 2 at 20, and three of its reasons changed the pick:

- Candidate 2 is true after a failed evaluation only when the nested process names a program that knows a new subcommand. That path is owed.
- Candidate 2 reaches a repository with its baseline pin. Candidate 1 reaches every repository with one plugin update.
- Candidate 2 depends on a nested process inheriting `LYNGON_AGENT_IDENTITY`, which nothing pins.

Grafted from candidate 2: the exact key of the GitHub server's helper in place of any host's, its page edits for the how-to and the decision record, a check with a bot author beside a helper of another tool, and a sentence at the program's writer that names the hook as a reader.

Added by the lead: the `closed` shape, after a real nested session under a closed door's lines got the operator sentence.
Both candidates had left it out for lack of a run.

Cut from candidate 1: the store path of the command in the reason clause, checks that repeat each shape on a second path, and a sentence that repeated who git commits as.

Rejected from candidate 2: the subcommand `inherited --because`, and carrying the program's reason into the nested line, which needs a channel between two parts that ship apart.

## Tradeoffs accepted

- We accept that a nested session is not told why the command resolved no identity, in exchange for a hook that reads no sentence of the program.
- We accept that `agent-identity session`, run by hand inside a session, still prints the operator sentence, in exchange for an unchanged program. The how-to says where to run it.
- We accept that the hook knows the words `git-credential --installation` and the rejected token of the program, in exchange for a fact that an operator's own variables cannot fake.
- We accept that the operator sentence stays in two files, as today, in exchange for word-for-word contexts under version skew.
- We accept that the five exits through `skip` speak in a nested session although a real session showed only one of them, because they share one line of code.

## Alternatives considered

- **The program owns it.** `session` reads the inherited variables, and a new subcommand answers the hook on the paths where no program runs. It keeps the reason and the truthful command. It lost on reach and on the new interface between the plugin and the baseline.
- **A new exported variable that names the App.** It reads no better than the author variable that exists, and a session on an older baseline does not export it.
- **Ask git and gh who acts.** The most direct fact, but it runs a credential helper at every session start, also in the operator's shell.
- **Parse the reason out of the program's sentence.** A bash copy of Python wording, and nothing fails when it drifts.

## Open questions and risks

- A nested session without lines keeps a `GH_TOKEN` that nothing renews, so its `gh` stops within the hour while git keeps working. The line and the how-to say so. Should such a start mint a token line of its own? That changes an inherited variable, which the settlement of 2026-12-09 left alone.
- Does `CONCEPTS.md` keep "the person who started the session" for the operator of a nested session? The new lines use no "you".
- Whether `claude plugin eval` hands the identity variables to a run is not measured. If it does, a run started from a session with an App gets the new line.

## Next implementation step

Add the stand-in inherited variables and the checks to `plugins/repo/hooks/tests/hooks.sh`, see them fail, commit, then change the hook.

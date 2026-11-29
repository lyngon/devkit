# The tool

`scripts/live-mutation.py` of this skill keeps one directory per proposal, `tmp/live-mutation/<session>/<name>/` at the root of the repository, where `<session>` is the session that proposed it.
Run it from the root of the repository, in the conversation that shows the proposal.
It refuses to work outside a Claude Code session.
It guards against a wrong judgment and an accident, and not against an agent that sets out to rewrite its files, its environment, its PATH or the repository's own `.git`.

Each command is one line of sh, run from the root of the repository.
`$LIVE_MUTATION_INPUTS` names the directory of the frozen inputs: the derive command writes them there, and the show and run commands read them from there.
Quote the command lines in single quotes, so that the tool's shell expands the variable and yours does not.

Three refusals are common to the commands:

- `no-conversation`: `CLAUDE_CODE_SESSION_ID` holds no session ID. Every command but `pending` refuses it, unless `--session` names the session.
- `bad-name`: a name is no kebab-case name, such as `org-import`.
- `corrupt`: a file of the proposal does not parse, or the proposal's digest is not the one that its commands, its inputs and its rendering give. `pending` lists such a proposal instead.

A proposal that the tool wrote before it had the OpenTofu form reads as one of the generic form, with no branch.

A command that runs git refuses `git-missing` when git is not on the PATH, and `git-failed`, with what git said, when a git command fails.

## propose

```sh
live-mutation.py propose <name> --derive '<cmd>' --show '<cmd>' --run '<cmd>' --check '<check>=<cmd>'...
```

It derives the inputs, renders them, runs each check once and prints the proposal: the digest, the command that runs, the rendering and each check's result.
It takes the digests of the inputs before the checks run, since a check reads live state and never writes the inputs.
It ends with the command that runs the proposal on a go-ahead, which names the tool by its absolute path, so a later turn needs no search for it.
A name is kebab-case and says what the live mutation does.
Proposing a name again replaces a proposal that has not run, and its digest changes.
A check that passes before the run shows nothing yet: give it a demonstration.
The proposal keeps the branch that HEAD is on, for `pending`.
A proposal of this generic form always waits for a go-ahead.

Its refusals:

- `already-ran`: a proposal of that name ran. Propose under a new name.
- `derive-failed` or `show-failed`: the derive or the show command exited with a status other than 0. The refusal names the file that holds its output.
- `inputs-changed`: a check changed an input while it ran. Fix the check and propose again.
- `unhidden-values`: a command that you wrote runs an OpenTofu command that prints values, which the generic form never runs and a check of the OpenTofu form runs only against its own root module, as [What a command may print](#what-a-command-may-print) says. Nothing ran. The refusal names the command and what it reads.
- `unread-command`: a command that you wrote names `tofu`, and the tool cannot read it. Nothing ran. Spell the OpenTofu command out in the command.
- `saved-plan`: the derive command of the generic form wrote an OpenTofu saved plan into the inputs. There is no proposal, and the tool wrote nothing that the derive printed. Propose the plan in the OpenTofu form.

## The OpenTofu form

```sh
live-mutation.py propose <name> --opentofu <root module> [--destroy] [--target <address>]... [--check '<check>=<cmd>']...
```

The root module is a directory relative to the root of the repository.
The tool writes the derive, show and run commands itself, and adds the check `no-changes` before the checks you give.
For `--opentofu environments/sandbox`, they are:

```sh
tofu -chdir=environments/sandbox plan -no-color -input=false -out="$LIVE_MUTATION_INPUTS/plan"
tofu -chdir=environments/sandbox show -no-color "$LIVE_MUTATION_INPUTS/plan"
tofu -chdir=environments/sandbox apply -no-color -input=false "$LIVE_MUTATION_INPUTS/plan"
tofu -chdir=environments/sandbox plan -no-color -input=false -detailed-exitcode
```

With `--destroy`, both plan commands take `-destroy` after `-input=false`.
With `--target`, both take `-target=<address>` for each address after that, so that `no-changes` judges only the part of the root module that the plan changes.
They run the `tofu` on the PATH that the tool has.
`$LIVE_MUTATION_INPUTS` is an absolute path, so `-chdir` leaves the plan file where the tool looks for it.
Two plans of one state differ byte for byte while `tofu show -no-color` renders them alike, which is why the tool compares renderings.
`no-changes` exits 2 before the apply and 0 after it, so its run before the apply is its failing run.

The tool reads the JSON of the plan and of the root module's state from `tofu show -json` into memory and never writes either to a file, since both hold sensitive values in plain text.
`tofu` prints a value that the plan or the state marks sensitive where it loses the mark, as in the output of a `terraform_data` resource whose input holds one.
So each command prints into a file that has no name, and before the tool writes what it printed, as the rendering or under `outputs/`, it replaces each such value with `(sensitive value hidden by live-mutation.py)`.
It finds a value of a root variable declared sensitive, a value under a mark of a resource change, of a change made outside OpenTofu or of an output change, and a value under a mark of a resource or an output of the state, in any module, printed as it is, quoted with escapes or as a heredoc.
The state holds what the plan cannot know yet, such as a value that the apply generates, and what a `-target` plan leaves out.
Before the run, a command that printed one stops the proposal or the run, and after it the tool only hides it.
The generic form hides nothing, since the tool cannot read what its inputs mark sensitive, so it runs no OpenTofu command that prints values.

The proposal ends with its route.
It needs no go-ahead only when none of these holds, and otherwise it waits and the output gives each that holds:

- A resource change of the plan has no action, an action beyond no-op, create, read and update, such as a delete, a replace or a forget, or a form that the tool cannot read.
- A resource change of the plan imports an object, which the state of the root module never held.
- The configuration of the plan, in the root module or in any module that it calls, holds a provisioner, which runs code that the plan does not show.
- The plan takes `--target`, since the tool judges the route of a plan of the whole root module only.
- `TF_CLI_ARGS` or a `TF_CLI_ARGS_` variable is set in the tool's environment, since the form takes no plan argument beyond its own.
- `TF_DATA_DIR` is set in the tool's environment, since it picks a backend and a state that `-chdir` does not.
- `tofu -chdir=<root module> workspace show`, run in the tool's environment, fails or names a workspace other than `default`, as `TF_WORKSPACE` or a selected workspace does.
- HEAD is detached, so the action record has no branch to wait on.
- HEAD is on the default branch of origin, so no pull request will take the action record.
- The tool cannot read the default branch of origin, a rule file there names `unprotected-roots` in a form that the tool does not read, or no rule file there lists the root module or a directory above it, as [The declaration](#the-declaration) says.

When it needs no go-ahead, the output names the rule file and gives the command that runs without one, to run only when you judge that the apply can be undone and that the plan reaches only the target that the rule names.
The command that runs on a go-ahead follows it.
When it waits, the output gives the command that runs on a go-ahead.

The tool reads none of the other variables that choose a backend, a provider or the configuration of the CLI, such as `TF_HTTP_ADDRESS`, `TF_FORCE_LOCAL_BACKEND`, `TF_CLI_CONFIG_FILE`, `TF_REATTACH_PROVIDERS` and the `TF_VAR_` variables, so whether one of them points the apply elsewhere is yours to judge.

A destroy is planned with `--destroy`, and it always waits, since its plan deletes every resource.
An import is an `import` block in the code, and its plan always waits.
A plan that needs `-target` takes `--target`, once for each address.
A plan that needs any other argument, such as `-replace` or `-var-file`, has no form: stop and tell the owner.
A forced replacement can take `tofu taint` in the generic form, and then the plan in the OpenTofu form.
`tofu import`, the `state` commands and `tofu force-unlock` go through the generic form, and all of them always wait.
A command that has no inputs, such as `tofu force-unlock`, derives nothing (`--derive true`) and shows what it acts on.

Beyond those of the generic form, its refusals:

- `bad-root`: the root module is absolute, holds `..`, passes through a symlink or names no directory. Name the directory itself, relative to the root of the repository.
- `reserved-check`: a check you give is named `no-changes`, which the form adds itself. Name it otherwise.
- `plan-unreadable`: `tofu show -json` failed, or printed no JSON with a list of resource changes and a configuration of modules that the tool reads.
- `state-unreadable`: `tofu show -json` failed on the state of the root module, or printed no JSON object, or one with a module whose resources or modules the tool cannot read.
- `sensitive-value-shown`: the derive, the show or a check printed a value that the plan or the state marks sensitive. There is no proposal, and the refusal names the files where the tool hid the value. When a check of yours printed it, fix the check and propose again. Otherwise stop and tell the owner, since the generic form refuses an OpenTofu plan.
- `nothing-to-apply`: the plan changes nothing, since `no-changes` passes, so the check could never fail.

### The declaration

A rule file declares root modules unprotected with a list of directories under `unprotected-roots:` in its frontmatter:

```markdown
---
unprotected-roots:
  - environments/sandbox
---
```

- The tool reads the `.md` files directly under `.claude/rules/` at the default branch of origin, with git, which ignores the replacement objects of `git replace`. It asks origin which branch and commit that is, with `git ls-remote --symref origin HEAD`, and reads the files at `refs/remotes/origin/HEAD` only when that ref names the same branch at the same commit. A rule file that only your branch or the working tree holds counts for nothing.
- When no remote is named `origin`, when origin cannot be reached, when its HEAD names no branch, or when `refs/remotes/origin/HEAD` is missing or names another branch or commit, no root module counts as unprotected, and the reason says what differed. Fetch origin, run `git remote set-head origin --auto` and propose again.
- A directory covers every root module at it or below it, matched on whole path components, so `environments/staging` covers `environments/staging/eu` and not `environments/staging-old`.
- The key stands once, on a line `unprotected-roots:` alone, and a block list follows it with one item per directory. An item is a plain relative directory of letters, digits, `_`, `.`, `-` and `/`, with no `..` and no glob. No comment stands between the key and the next key, at any indent.
- The tool reads the frontmatter of a rule file that names `unprotected-roots` line by line, as a mapping.
  Each line at the left margin is a key, or an item under a key above it.
  Each value is a plain or quoted scalar that ends on its line, or stands below its key.
  The tool does not read any other value, such as a quoted scalar that spans lines, a flow collection, a block scalar or an anchor, since a value that goes on past its line can hold a line that looks like `unprotected-roots:` and is text.
- A rule file that names `unprotected-roots` in any other form makes every proposal of the OpenTofu form wait, and the reason names the file. A rule file without the key counts for nothing.
- The reader is `scripts/unprotected_roots.py`, beside the tool, which imports it.

## What a command may print

The tool hides only the values that the frozen plan of the OpenTofu form and the state of its root module mark sensitive.
So before any command runs, it reads each command that you wrote: every command of the generic form, the checks of the OpenTofu form and the command of `demonstrate`.
It reads them as the plugin's OpenTofu hook reads a command in the shell, with the plugin's `hooks/opentofu_commands.py`, through `bash -c`, `sh -c`, `eval`, here-documents and `xargs`.
These OpenTofu commands print values: `plan`, `apply`, `destroy`, `refresh`, `test`, `show`, `output`, `console`, `state show` and `state pull`.

- The generic form runs none of them, and a saved plan among its inputs stops the proposal and the run.
- A check or a demonstration of the OpenTofu form runs one only against the root module of the form. Its `-chdir` names that directory, the command holds no `cd`, `pushd` or `popd` and sets no `TF_` variable, the run takes no `-state`, `-var` or `-var-file`, and a `show` reads no file but `"$LIVE_MUTATION_INPUTS/plan"`.
- A command that names `tofu` and that the tool cannot read, as where a variable or a substitution hides what it runs, is refused. A script that runs `tofu` and that the command runs without naming `tofu` is not read, so name `tofu` in the command itself.

Read any other root module, and any other value of OpenTofu that you need, in the shell, outside the proposal.
A refactor across root modules goes through `moved`, `removed` and `import` blocks in the OpenTofu form.

## demonstrate

```sh
live-mutation.py demonstrate <name> <check> '<cmd>' [--session <id>]
```

It runs a variant of a check's command against a state where the property does not hold, and logs it, so that the record shows the check can fail.
With `--session`, it logs the demonstration in the proposal of that session, as for a run whose session ended before it wrote the record.
It refuses `bad-session` and `not-found` as `record` does, `no-such-check` for a check that the proposal does not have, `unhidden-values` or `unread-command` for its command, as for `propose`, and `plan-unreadable` or `state-unreadable` for a proposal of the OpenTofu form whose frozen plan or state `tofu show -json` cannot read.
The tool hides a sensitive value in its output as for a check.

## run

```sh
live-mutation.py run <name> <digest> --go-ahead '<the words of the owner>'
live-mutation.py run <name> <digest>
```

It derives and renders again from live state, runs the command once when the rendering is still the one the proposal showed, then runs every check again.
With `--go-ahead`, any proposal runs, and the go-ahead is quoted word for word, with each `'` in it written as `'\''`.
Without it, only a proposal of the OpenTofu form runs, and only when its output said that it needs no go-ahead and the tool still finds so.
For that it reads the frozen plan's JSON, its environment and the rule files again.
A proposal that was shown waiting never runs without a go-ahead, whatever changed since.
The log then names the rule file and the commit it was read at, in place of the owner's words.

It checks these in order, and each refusal changes nothing live:

1. `no-conversation`, as for every command.
2. `empty-go-ahead`: `--go-ahead` holds no words. Quote the owner's go-ahead word for word.
3. `bad-name`, as for every command.
4. `not-in-this-conversation`: another session showed the proposal. Propose it again here and ask again.
5. `corrupt`, as for every command.
6. `digest-mismatch`: the digest is not the one the proposal has now, as after a second propose. Show the owner the proposal at its digest and ask again.
7. `already-ran`: a proposal runs once, with a go-ahead or without one. Propose again from the new live state.
8. `unhidden-values` or `unread-command`: a command that you wrote may print values that the tool cannot hide, as in a proposal that the tool made before it read commands. Propose again.
9. `inputs-changed`: a frozen input changed after the proposal. Propose again.
10. `plan-unreadable` or `state-unreadable`, for the OpenTofu form, while it reads the frozen plan and the state again, and `git-missing` or `git-failed`, without `--go-ahead` only, while it reads the rule files again.
11. `needs-go-ahead`, without `--go-ahead` only: the proposal runs only on the owner's go-ahead. The refusal gives each reason, and says so when the proposal was shown waiting. Show the owner the proposal and ask.
12. `drift-check-failed`: deriving or rendering again failed. The refusal names the directory that holds its output. `plan-unreadable` here means that `tofu show -json` cannot read the plan derived again, `state-unreadable` that it cannot read the state, and `saved-plan` that the derive command of the generic form wrote an OpenTofu saved plan.
13. `sensitive-value-shown`: deriving or rendering again printed a value that the frozen plan, the plan derived again or the state marks sensitive. Act as for the refusal of `propose`.
14. `drifted`: live state no longer gives the rendering the proposal showed, and the refusal prints the difference. Propose again and ask again.

A run locks its proposal from the check for `already-ran` until it starts its command or is refused.
A second run of the proposal waits for that lock, so two runs started together run it once.

A run can take longer than a command in the foreground may, as a landing zone upgrade does.
Start such a run in the background and wait for it to end.
The tool writes the run's output, with each sensitive value hidden, to the file that it names under `outputs/` once the run ends.

After the run, the tool reads the state again, since the apply may generate a sensitive value that the plan could not know.
When `tofu show -json` cannot read the state, it refuses `state-unreadable` with how the run ended, keeps nothing that the run printed and runs no check after it.
This refusal alone comes after the run changed live state.
Judge the result from live state, and write the record, which says that the run has no end in the log.

## record

```sh
live-mutation.py record <name> [--session <id>]
```

It writes the action record as one or more Markdown files, `record-1.md` and on, each within the size of a GitHub comment, and prints their paths.
The record of a run without a go-ahead says that no go-ahead was asked, and names the rule file and the commit it was read at.
Post each one, in order, with `gh pr comment <number> --body-file <file>` or `gh issue comment <number> --body-file <file>`, then run `posted`.

Its refusals:

- `bad-session`: `--session` names no session ID. Name the session that `pending` lists.
- `not-found`: the session holds no proposal of that name.
- `not-run`: the proposal has not run.
- `check-never-failed`: a check has no failing run. Give it a demonstration. The refusal prints the `demonstrate` command for it, with `--session`.

## posted

```sh
live-mutation.py posted <name> <url>... [--session <id>]
```

It logs the URLs of the comments that hold the action record, which `gh pr comment` and `gh issue comment` print, so that `pending` no longer lists the run.
It refuses `bad-session`, `not-found` and `not-run` as `record` does, and `bad-url` for an argument that is no `https://` URL.

## pending

```sh
live-mutation.py pending
```

It lists the runs whose action record has no URL yet, in the order they ran, from every session of this working tree.
A run counts for the branch that HEAD was on at its proposal, and the list holds the runs of the branch that HEAD is on now.
A proposal that the tool wrote before it kept the branch counts for no branch, so `pending` lists none of its runs.
Each comes with its `record` and `posted` commands, which name its session.
Once the pull request is open, `build:pull-request` posts every record that `pending` lists.
It exits 1 when it cannot read a proposal, and names the file, since that run may wait too.
It refuses `detached-head` when HEAD is on no branch.

When a session ended before it posted the record of its run, the proposal stays in its session's directory, and `pending` lists the run.
The next session writes that record with `--session <the session>`, posts it, runs `posted` with the same `--session`, and proposes again from live state.
A demonstration that the record lacks takes the same `--session`.

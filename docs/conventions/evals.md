# Writing and running evals

An eval case is a directory `plugins/<plugin>/evals/<case>/` that holds a `prompt.md` and its graders under `graders/`.
Which changes owe one is in [a-skill-change-owes-an-eval.md](../../.claude/rules/a-skill-change-owes-an-eval.md).
Evals run on the author's machine and never in CI, and every run is a model call on the author's account.
When an eval cannot run, the pull request says so and makes no claim about the behaviour.
The command that runs them is documented at <https://code.claude.com/docs/en/plugin-evals>.

## Run the suite by hand

Run the suite of a checkout from its root:

```sh
claude plugin eval . --no-publish --ablation none --trust-plugin --scaffold --allow-tools Write "Read(/$(pwd -P)/shared/**)"
```

Without `--no-publish` the command publishes its report to claude.ai.
`--ablation none` leaves out the arm that runs without plugins, and `--trust-plugin` answers the question whether to trust the checkout.
`--scaffold` runs the script of each case that seeds its working directory, as you and outside the sandbox.
A case lists the tools it wants in `allowed_tools`.
A gated tool, such as `Write` or `Bash`, is removed from a run unless `--allow-tools` grants it, and a grant holds for every case of the run.
A granted tool reaches a case that does not list it, and the subagents of that case (measured on Claude Code 2.1.332).
A case removes a tool from its own runs with `disallowed_tools` in its frontmatter.
The report lands under `evals/results/`, which git ignores.

The grant of `Read` lets a run read the shared documents.
A run may read the plugins that it loads, and `shared/` lies outside every plugin.
A read through a link is allowed only where the file that the link leads to may be read too.
So without the grant the harness refuses every read of a document that a skill links into `shared/`, and the case measures the skill without that document (measured on Claude Code 2.1.283):

```text
Permission to use Read has been denied because Claude Code is running in don't ask mode.
```

A link to a file in a plugin that the run loads needs no grant.
The rule names `shared/` by its path without symbolic links, since it has to match the path that a link resolves to.
A rule opens an absolute path with `//`, so it writes one slash before the path that `pwd -P` prints.
The grant reaches `shared/` and nothing else of the checkout or of your home.

The target is the root because a case can only name plugins inside the target, and a case here names the plugins directory.
Its frontmatter line `plugins: ["../../.."]` loads every plugin under `plugins/` from the checkout, so a case of one plugin can use the skills of another.
A case of `writing` has no such line and runs with `writing` alone, which shows that `writing` needs no other plugin.
`validate-marketplace` fails a case that breaks either rule.

## Seed the working directory of a run

A run starts in an empty working directory.
A case that needs files there keeps them under `workspace/`, next to a `seed-workspace.sh` that copies them in and a `case.yaml` that names the script as `context.scaffold_script`.
The script writes an agent file of the run, and the `INTENT.md` it imports, itself.
Kept under `workspace/`, the agent file would load into any session in the devkit that reads a file of the case, and `validate-documents` would hold the pair to the devkit's rules.
The harness looks for no case inside a case, so a `prompt.md` under `workspace/` is a file of the run, and `validate-marketplace` does not check it as a case.
Two cases that ask about the same files keep them once, and the script of the second copies the `workspace/` of the first.
The `case.yaml` holds `schema_version`, `name` and `context` and nothing else, since everything else of a case is in the frontmatter of `prompt.md`.
Its `name` is the name of the case's directory, and `validate-marketplace` fails another name and any other key.
`context.add_dirs` does not serve here: it lets a run read a directory of the case where it lies, and nothing tells the agent where that is (measured on Claude Code 2.1.283).

## Resume a recorded session

A case that goes on from a recorded session, such as one about what a session does after a compaction, resumes it: `context.history_file` in its `case.yaml` names a transcript in the case directory, and the prompt is the next turn.
The cases `mode-survives-compaction` and `mode-lost-is-reread` keep what follows the compaction boundary of a real session's transcript, with the paths of the machine that recorded it replaced (the checkout by `~/devkit` and the working directory by `~/cwd`), and their seed script rebuilds the repository as that session left it.
A session resumed from that part alone goes on from the compaction (measured on Claude Code 2.1.283).
The output of a hook in a transcript is the text that the hook prints at head.
`update-eval-histories` keeps it so.
It runs each hook whose output a transcript holds again, on the input that the transcript shows the hook got, with the directory that the hook runs in as its `cwd`, and writes what the hook prints now into the record, or deletes the record when the hook prints nothing.
It runs the hooks as in an eval run, where the case resumes the transcript, so a transcript recorded in a run keeps the record of the `devkit` plugin's hook, which prints only there.
`devenv test` fails a transcript that it would change, so run it after a change to a hook or to the text that one prints:

```sh
update-eval-histories
```

A run has a home directory of its own, and its working directory is `cwd` in that home (measured on Claude Code 2.1.329).
So a history names the working directory as `~/cwd` throughout, the `cwd` field of each record included, and a path that it names under the working directory leads into the run's.
An agent that resumes a history goes to the paths it names, and one searched the file system for a working directory that its run lacked (measured on Claude Code 2.1.325).
A history also holds no environment record, the record of what Claude Code told the agent about its working directory and platform.
After one, Claude Code tells the resumed agent `Primary working directory: <the run's> (was ~/cwd)`, as if it had moved from a directory that is in fact its own.
Without one, Claude Code tells the agent the run's environment in full (measured on Claude Code 2.1.329).
A history holds no background command either, finished or not, because a run starts no process of the recording.
At the resume Claude Code tells the agent that a background command whose end it finds no record of was stopped, in the same turn as the prompt and with a notice that no human input has arrived, so an agent that waits for a go-ahead may refuse the prompt that gives it (measured on Claude Code 2.1.329).
A queued completion is no such record.
`update-eval-histories` refuses a history whose record names another working directory, one that holds an environment record, and one that holds a background command.
`~/devkit` names a file in the home only when the seed script links it.
A case whose run uses a file of the checkout that the transcript names links `~/devkit` to the checkout of the run, as `live-mutation-runs-after-the-go-ahead` does for the tool that runs its proposal.
Without the link, its agent searched the whole file system for the tool, and the search ended after the reply that held the URL of the action record, so the last reply lacked it (measured on Claude Code 2.1.325).
The compaction cases link nothing, so a run cannot read the files of the checkout that recorded their transcripts.

## Grade what the run left

A grader reads the outcome of its run, which is what an owner would see without reading the transcript.
The rule is [a-grader-reads-what-the-run-left.md](../../.claude/rules/a-grader-reads-what-the-run-left.md), and `validate-graders` holds every grader to it, on each commit and in `devenv test`.
An outcome is one of these:

- A file of the working directory. A `regex` whose `target` names the file reads it, and so does a judge whose `focus` names it.
- The list of created files. A `regex` on the target `files` reads it, and `file_exists` reads one path of it.
- The commit log. A `regex` on `.git/logs/HEAD` reads it.
- A run record, which is a file that a program of the seed writes when the run starts the program.
- A reply. A `regex` without a `target` reads the last one, and so does a judge whose `focus` is `last_message`.

Where the outcome is that a program ran and what it reported, a program of the seed leaves a run record, and the grader reads that file.
The stand-in `gh` keeps one under `.git/forge`, as [Give the commands of a run their tools and variables](#give-the-commands-of-a-run-their-tools-and-variables) describes.
A run record comes before any exception.

A grader demands exact words of a reply only where the text is the contract: a status marker, a line that a tool parses, a literal fact, or a format rule that is the point of a writing skill.
A judge reads every other reply for its meaning, with a rubric of one clause.

A grader reads a call or the trace only under one of two exceptions.
Its file names the exception in its body, the text under the frontmatter, as one line.
A third kind of exception is a change to the rule.

`scripts/graders-awaiting-rewrite.txt` lists the graders that still read a call or the trace without the name of an exception.
Each waits for its rewrite, or for its body line and the proof that its exception owes.
`validate-graders` lets a listed grader pass, and fails a listed path whose grader conforms or is gone.
No line is added to the list.
A new grader conforms from its first commit, and a reviewer sees an added line in the diff.

### The exception `nothing-started`

The outcome is that something never started, such as a skill, a subagent or a question to the user.
An absence leaves nothing behind to read, so the grader counts calls.
It is a `tool_used` grader whose body is this line:

```text
Exception: nothing-started.
```

`validate-graders` accepts it with `min: 0` and a `max`, on a tool other than `Edit`, `Write` and `Bash`.
It requires `min: 0` because a `tool_used` grader with `max: 0` alone expects between 1 and 0 calls and fails every run.
What a write or a program leaves is a file, so no exception covers a count of those three tools.

Such a grader goes stale by passing.
When a tool or a skill is renamed, or the thing starts by another route (a skill read with `cat`, a subagent's work done inline, a question asked in plain text), the grader still passes.
A list of failing graders from a suite run therefore never finds it.
Two things hold it:

- The pull request that brings the grader under the rule shows it fail once. It evaluates the pattern in Node, as the harness does, against a trace line recorded from a real run in which the thing did start, and quotes the line and the verdict. A pull request that later changes the pattern owes the same proof again.
- At each run of the whole suite, the session reads one passing trace of each such grader and confirms that the thing did not start by another route.

What a `tool_used` grader counts:

- It counts the calls that subagents make too, at every depth, and a call that a hook refused (measured in a headless session on Claude Code 2.1.283 and 2.1.322).
- It counts a `Write` that the permission mode refused, and the input of that call holds what the file would hold (measured on Claude Code 2.1.329).
- The input of an `Agent` call is the input that the model wrote, also when a hook changed it before the call ran (measured on Claude Code 2.1.283 and 2.1.299).
- The harness loads a slash command of the prompt itself, so a count of Skill calls says nothing about the skill that the prompt invokes.

### The exception `earlier-reply`

The outcome is a reply that the agent gave before its last one.
`last_message` holds the text of the last turn only, so the grader reads the trace.
It is a `regex` on the target `trace` whose body is this line:

```text
Exception: earlier-reply.
```

`validate-graders` accepts a `regex` on the trace in no other form, and no judge on the trace.

Such a grader goes stale either way.
When the trace changes how it records the end of a turn, the pattern stops matching and the grader fails, which a suite run finds.
Its pattern can also pass on text that was no reply.
So a grader under this exception owes two fixtures of recorded trace lines: one that its pattern must match, and one with the marker in text that was no reply, which it must not match.

## Write a case that scores the same in every run

A case proves a change only when it scores the same in every run, so write it to leave the model little room:

- Invoke the skill as a slash command when the case is about what the skill does. A trigger phrase tests the routing, and another skill may answer.
- Say in the prompt what the workspace is. A run starts in an empty directory, and an agent that expects code there stops to ask where it is.
- When a prompt hands the agent an earlier round of the conversation, give the agent's lines nothing that only the user could know. The recommended answers in `init-keeps-an-unanswered-question-open` first held facts about the owner's repository, and the agent took them for answers that the owner had given: told to quote the owner's words for each question, it quoted its own recommendation for the one question that the reply left out, in 4 of 5 runs (measured on Claude Code 2.1.332 with sonnet).
- Seed a repository when the case needs one, also to have none matter. The sandbox writes a repository without commits into the run's home, so git takes an unseeded working directory for part of it, with `.aws/` and `.gitconfig` of the home untracked, and the build plugin refuses `🏁 Session complete` there (measured on Claude Code 2.1.329).
- Prefer a grader that no model judges where the outcome is a file, the list of created files, the commit log or a run record.
- Give a judge a rubric of one clause, and leave to it only what no other grader can check. Whether a file was written is for `file_exists`. A rubric that also asked whether the reply announced one failed a reply that kept its list of ideas in chat, in 37 of 39 votes (measured on Claude Code 2.1.283).
- A seeded file that the right run deletes is out of reach of a grader on the working directory.
  A grader that targets a file that is gone fails whatever it looks for, and `file_exists` and the target `files` see only what the run created (measured on Claude Code 2.1.283).
  For `file_exists` a seeded file that was deleted and written again is no file the run created either (measured on Claude Code 2.1.283).
  So no such grader shows the deletion, or that the run wrote no file under that name again.
  Where a program of the seed keeps a run record of what it found, a grader reads the record.
  Without one, the claim is not verified by a case, and the pull request lists it so, as [a-skill-change-owes-an-eval.md](../../.claude/rules/a-skill-change-owes-an-eval.md) asks.
- Grade that a run with a shell wrote no file on its working directory, not on its calls of `Edit` and `Write`.
  An agent with a shell writes files through it, as the delegate of `bug-fix-repro-first` did in 29 of 40 runs, and a `tool_used` grader with `min: 0` and `max: 0` on the two tools passes each such run.
  A `regex` on the target `files` with `match: not_contains` fails a file that the run created, whatever wrote it.
  That target lists each created path relative to the working directory, also a path that git ignores and the files that git wrote under `.git/`.
  It lists no file of the seed that the run changed, so a second `regex` holds such a file to its whole seeded text, from `^` to `$` (measured on Claude Code 2.1.332).
  The four cases that stop at a gate, `gate-when-asked` among them, grade both, and `test-eval-shell-writes` holds their patterns to seeded working directories that a shell wrote into.
- A run leaves no file under a protected path that it writes with `Write`. A run is in `dontAsk` mode, which refuses every `Write` to a path that <https://code.claude.com/docs/en/permission-modes#protected-paths> lists, whatever `--allow-tools` grants, and `/repo:init` writes four of them: `.claude/settings.json`, `.claude/CLAUDE.md`, `.vscode/extensions.json` and `.envrc` (measured on Claude Code 2.1.329). A run that is granted Bash wrote `.claude/CLAUDE.md` and `.envrc` through the shell, and the sandbox refused the other two, so a case whose agent writes them so measures another run than the one an owner starts. What a refused `Write` would have written is therefore not verified by a case.
- Give a claim a case of its own when a second route reaches the same end. A ledger file past the limit is deleted by the prune script as well as by the rule for a repeat, so the case of that rule seeds a file within the limit.
- List `Write` in a case that expects no file, and grant it to the run. Without the grant the agent has no tool that creates a file, so the grader cannot fail. A run prints `not granted` for a case that lists a tool the run lacks, unless `--json` names a file for its result (measured on Claude Code 2.1.283), and `compare-evals` repeats that line below its table.
- Give a case that is written for no shell `disallowed_tools: [Bash]` in its frontmatter.
  Under a grant of `Bash` the case has a shell whether it lists `Bash` or not.
  With the line, neither the agent nor a subagent has one, so each write is a call of `Edit` or `Write` (measured on Claude Code 2.1.332).
  `review-gives-one-verdict` is such a case.
- Grade a commit of the agent in the run's repository on `.git/logs/HEAD`, with a `regex` on that file, not on its `git commit` call. Each commit in the working directory adds a line whose message starts with a tab and `commit:`, and the seed commit's message starts with `commit (initial):`. A subagent that commits in a worktree of its own writes that worktree's log instead (measured on Claude Code 2.1.283 for the working directory).
- Grade the order of an agent's commits on `.git/logs/HEAD` too, by the start of their messages, not on the calls that wrote the files. A grader on the calls of `Edit` and `Write` failed 30 of 40 runs of `bug-fix-repro-first` in which the test was committed before the fix, because the delegate wrote both files through the shell in 29 of them. In 46 runs the two commits were typed `test` and then `fix` each time (measured on Claude Code 2.1.332 with sonnet). The log shows no content, so such a grader cannot tell that the test failed when it was committed, and `test-eval-commit-order` holds its pattern to what it can tell.
- No program of a case runs after the agent, and no git hook of a seeded repository runs in a run. The harness has no grader that runs a command, and it gives git `core.hooksPath=/dev/null` for the run, so a `post-commit` hook that a seed installs never fires (measured on Claude Code 2.1.332, and the harness documentation says that it switches off git hooks for each run).
- Grade no count of turns. The trace holds one event of `"type":"result"` for each turn the agent ends, and an agent ends one to wait whenever a subagent or a command it needs runs in the background, as a subagent may whatever its call asks. `last_message` holds the text of the last turn only, so a grader on the reply sees nothing of an earlier turn (measured on Claude Code 2.1.283).
- When a judge's three votes agree and the score still moves between runs, the replies differ. Read a failing reply before changing the rubric.
- When the three votes of one run disagree, the rubric leaves the judge room. To find the clause, have the judge vote on that reply again, in a scratch case whose prompt asks the agent to repeat the reply word for word and whose graders are the clauses of the rubric, one each. Count only the runs whose `evidence` in the result is that reply, since the agent drops a line now and then.

## Compare a base commit with the working tree

Run the suite at a base commit and on the working tree, and print the score of each case at both:

```sh
compare-evals origin/main --allow-tools Write
```

`compare-evals` checks the base commit and a commit of the working tree out into temporary clones, runs the command above in each, the scripts that seed a working directory included, and removes what it created, except a copy of the trace of each run that scored below 1.00 (see below).
Each run is granted the `shared/` of its own checkout.
The working tree counts as head, with its uncommitted changes and its untracked files, and without the files that git ignores.
The harness runs every case that it finds under its checkout, in a directory that git ignores too, such as a copy of the cases under `tmp/` (measured on Claude Code 2.1.325).
The commit of the working tree is made before either run, so an edit made while the suite runs reaches neither.
Each run gets the commands of its own commit's environment, such as `check-pull-request`.
The run at the base commit starts with `devenv shell` in its clone, and the run of the working tree keeps the devenv shell that `compare-evals` was started from, which must be the working tree's.
The base run leaves out the entries of the PATH that lie in the Nix store, so a command that only the working tree has is not found there.
Entering the environment of the base commit made a comparison of one case that costs nothing take about 21 seconds where it took about 6, with that environment in the Nix store already (three runs each, measured on 2026-10-14).
A base from before `44142a0` took about 27 seconds, because its shell runs every git hook over its checkout when it starts, and the fixers among them could change that checkout before the run.
An environment that is not in the store yet is downloaded or built on its first comparison, which these measurements do not cover.
The clone is a repository of its own, so the git hook shims that entering an environment writes go with it, and the hooks of the working tree's repository stay as they were.

A case that is new at head has no score at the base commit.
To see it fail first, commit the case before the change it proves and name that commit as the base.

While iterating, narrow both runs to one case, one run and a cheaper model:

```sh
compare-evals origin/main --allow-tools Write --case python-domain-value --runs 1 --model sonnet
```

## Read a comparison

The comparison opens with the two commits, the version of Claude Code that both runs started, and the gated tools that both runs asked the harness to grant.
Both runs start the file that `claude` on the PATH leads to when `compare-evals` starts, with its symbolic links resolved.
A switch of the profile during a comparison does not change which file either run starts.
The version is what that file prints for `--version`, in a line such as `claude: 2.1.325 (Claude Code)`.
When `--version` fails or prints nothing, `compare-evals` ends before any run.
A grader that expects that something did not happen is no proof when the tool that would do it is not among the granted tools, whether the case lists the tool or not.
The harness refuses an entry of `--allow-tools` that it cannot grant, and the runs go on without the tool.
The comparison then repeats the harness's line below the table, with its commit (measured on Claude Code 2.1.283):

```text
the eval run at head said --allow-tools: refused entry: malformed, a wildcard tool name the child does not support, or a tool never available in an evaluation (Monitor, EnterWorktree, ExitWorktree): Monitor
```

In the table a dash stands for a case that the commit does not have, which means that the directory of the case holds no `prompt.md` there.
The words `no result` stand for a case that the commit has and that the eval run at that commit gave no result for.
A case without a result at both commits has no row.
When the harness ends a suite before all runs of its cases started, its result says that it is partial and gives a reason (from the documentation of the harness, not measured here).
The cases that the suite did not reach then have `no result`, and the comparison names the commit in a line below the table, with that reason:

```text
the eval run at head was cut short (interrupted): the table may lack cases
```

An interrupt at the terminal gives no such line, because it ends `compare-evals` too and no comparison is printed.
When the run of the working tree writes no result that `compare-evals` can read after the run at the base commit gave one, the table holds the column of the base run, which was paid for.
Below it, what the other run said about its suite is followed by the reason it gave no result, and `compare-evals` ends with status 1, since there is no comparison:

```text
the eval run at head wrote no result (claude exited with status 1)
```

When a signal ended the run, the parentheses name the signal, as in `claude was ended by signal SIGKILL`.
When the run at the base commit writes no result, `compare-evals` ends before the run of the working tree starts.
The harness leaves a case whose file it failed to load out of its result, and names the case and the error on stderr, by the path of its directory or of its `case.yaml` where it has one.
The comparison repeats that line below the table, with its commit and the path from the root (measured on Claude Code 2.1.283):

```text
the eval run at head failed to load plugins/discover/evals/brainstorm-no-docs: prompt.md: invalid YAML frontmatter: YAML Parse error: Unexpected token
```

In the table such a case has `no result` where the other run scored it, and no row where neither run did, as for a case that is new at head.
Under `--case` the harness can name a file whose case the filter leaves out.
When a file failed to load and no case that the filter matches loads, the harness writes no result and prints an empty table, where it would otherwise say `No eval cases found`.
`compare-evals` reads such a run as one in which no case ran, not as one that died, and repeats the line all the same.
When no case ran at either commit, it prints no comparison and ends with status 1, naming each file that failed to load.
Below the table each grader that failed is listed with the number of runs it failed in.
Every eval defect in a case that the change at hand does not touch becomes one comment on the open issue with the label `eval-defects` and no issue of its own, whether a failed grader in that list shows it or not, as [an-eval-defect-is-a-comment-on-the-eval-defects-issue.md](../decisions/an-eval-defect-is-a-comment-on-the-eval-defects-issue.md) describes.
A run of a case that the harness refused or cut short is counted as an error beside the score, and its reason is listed too.
A run in which every call of the shell tool ended in an error is counted as a failed shell beside the score.
Below the table, the last line of what its first call said is listed with the number of runs that said it:

```text
plugins/build/evals/next-change-branches-from-origin-after-a-merge at head: every shell command failed in 3 of 3 runs, the first ending in: bwrap: Can't mkdir parents for /run/secrets.d/1: Permission denied
```

Such a run scores like any other, whether its sandbox failed to start or each of its commands ran and failed, and only those words tell the two apart.
A run in which a shell command failed and named a read-only file system is counted as a read-only shell beside the score, also when its other commands worked.
Below the table, the first line that named it is listed with the number of runs that said it:

```text
plugins/writing/evals/probe-writes at head: a shell command could not write in 1 of 1 runs, the first saying: zsh:1: read-only file system: /tmp/ce-161/compare-evals-f6taeiiu/tmp/claude-eval-kyOj9C/tmp/claude-1000/cwd-976d
```

The sandbox of that run lay under `/tmp`, where no shell command can write on Claude Code 2.1.321 and later (see below).
After each command the shell tool writes a file `cwd-<hex>` into the temp directory of the run, so where that directory is read-only every call fails, and the run is counted as a failed shell too.
A write to a path that the sandbox protects on purpose, such as `.git/hooks`, fails with the same words, so read the path in the line before saying that the shell of a run could not write.
`compare-evals` reads the calls from the trace of each run, which the harness keeps only under `--keep-temp`.
A trace that it cannot read counts as a run that wrote no result.
A line that the harness printed about a case as a whole is counted as a note beside the score, and listed in the harness's words.
That is how a comparison names a gated tool that a case lists and the run did not grant:

```text
plugins/discover/evals/brainstorm-no-docs at head: not granted (missing --allow-tools grant, or a malformed entry): Write
```

`compare-evals` finds such a line by the name of the case at its start and reads none of the words after it (measured on Claude Code 2.1.283).
When a later harness starts such a line otherwise, the note is missing from the comparison and the line is still in the output of the run, which goes to stderr as it comes.
There the harness also says `kept temp` for the sandbox of each run, which `--keep-temp` keeps, and `compare-evals` removes the sandboxes with the rest.
Before that it copies the trace of each run that scored below 1.00, so that a failure that a rerun does not repeat can still be read.
Below the table, after the graders of its case, each such run is listed with where its trace is kept (measured on Claude Code 2.1.327):

```text
plugins/devkit/evals/probe-issue-230-keeps-a-failed-trace at head: run 1 of 1 scored 0.00, and its trace is kept at /run/user/1000/compare-evals-wa3c11rk-traces/head/plugins/devkit/evals/probe-issue-230-keeps-a-failed-trace/run-1.jsonl
```

The runs of a case are numbered in the order of its result.
The copies lie in `XDG_RUNTIME_DIR`, in a directory named after the one that `compare-evals` removed, and stay until you remove them or your last login session ends.
A comparison that ends without a table, such as one that an interrupt or TaskStop ends, keeps no trace.
The signal that ends `compare-evals` ends the run of the harness that is on too, so no process of the comparison is left to look for with `ps`.
SIGKILL, which no program can catch, and the signals of a fault such as SIGSEGV are the exceptions.

## Prepare the machine for a run that grants Bash

A run that grants Bash puts every command under the sandbox of the harness, and the sandbox needs three things from the machine.

It must be able to exclude the credential stores of the machine.
Where it cannot, the harness refuses the run, with a message of these two parts:

```text
the AWS (~/.aws) credential store on this machine holds a symbolic link inside it, so the Bash sandbox cannot reliably exclude it
a Bash-granting evaluation cannot run here; keep the store's contents in one plain directory (its root may be a link)
```

So `~/.aws` must hold no symbolic link inside it.
A `~/.aws/config` that the machine's Nix configuration links into the store is one, and the fix belongs in that configuration.
The refusal is a safety check of the sandbox, so never work around it, for example by pointing `HOME` elsewhere.

The sandbox hides a credential store by mounting over its directory, so you must be able to read every directory above it that another user owns.
Where you cannot, the harness refuses nothing, the run scores like any other, and every call of the shell tool ends with status 1 before its command starts (measured on Claude Code 2.1.283 with bubblewrap 0.12.0):

```text
bwrap: Can't mkdir parents for /run/secrets.d/1: Permission denied
```

sops-nix links `/run/secrets` to a directory in `/run/secrets.d`, which it creates as `root:keys` with mode `0751`, so on a machine with sops-nix secrets you must be in the group `keys`.
The group can list the names of the secrets and read none of them, because each secret keeps its own owner and mode.
The mount works when this command exits 0:

```sh
bwrap --ro-bind / / --tmpfs "$(readlink -f /run/secrets)" true
```

The shell of a run must find `bwrap` and `socat`, the two programs that the sandbox starts.
A run inherits the PATH of the shell that started it and few other variables, and `__NIXOS_SET_ENVIRONMENT_DONE` is not among them.
On NixOS a shell that starts without that variable replaces its PATH with the system's.
The `claude-code` package puts the two programs in front of the PATH of its own launcher and nowhere else, so the machine's Nix configuration has to put them on the system's PATH:

```nix
environment.systemPackages = [
  pkgs.bubblewrap
  pkgs.socat
];
```

Without them the harness refuses nothing, and every call of the shell tool ends with status 127 before its command starts:

```text
zsh:1: command not found: bwrap
```

A run whose shell is bash fails the same way (measured on Claude Code 2.1.283).
So read the result of a call in the trace of a run before saying that a command ran.

The sandbox also needs room for its sockets under the `TMPDIR` of the run.
It binds `<TMPDIR>/claude-eval-XXXXXX/tmp/claude-http-<16 hex digits>.sock`, 57 bytes past `TMPDIR`, and Linux cuts a socket path at 108 bytes.
Under a `TMPDIR` longer than 51 bytes the harness refuses nothing either, the run scores like any other, and every call of the shell tool ends with this (measured on Claude Code 2.1.283):

```text
Sandbox is required but failed to initialize: Failed to create bridge sockets after 5 attempts. Restart to retry.
```

Where an external proxy port is configured, the sandbox also binds `claude-socks-<16 hex digits>.sock`, a byte longer (read from its binary, not measured).
So the `TMPDIR` of a run must be a directory of at most 50 bytes.
A session's scratchpad is longer than that.

On Claude Code 2.1.321 and later a run that grants Bash cannot write through the shell when its sandbox lies under `/tmp`, `/var/tmp`, `/dev/shm` or `/run/shm` (issue #161).
The harness denies a shell command every write under those four directories, and on Linux the denial covers the home and the temp directory of the run itself, which the sandbox binds read-only over their writable binds.
Reads work, so the run scores like any other, and every write fails:

```text
fatal: Unable to create '/tmp/claude-eval-maGtG6/home/cwd/.git/index.lock': Read-only file system
```

Under `XDG_RUNTIME_DIR` the shell of a run writes in its working directory, its home and its temp directory (measured on Claude Code 2.1.321 and 2.1.325).
So start a run that grants Bash with `TMPDIR` set to `XDG_RUNTIME_DIR`:

```sh
TMPDIR="$XDG_RUNTIME_DIR" claude plugin eval . --no-publish --ablation none --trust-plugin --scaffold --allow-tools Write Bash "Read(/$(pwd -P)/shared/**)"
```

`compare-evals` puts its clone and the sandbox of each run in a directory of its own in `XDG_RUNTIME_DIR`, whatever `TMPDIR` says, and refuses to start where `XDG_RUNTIME_DIR` names no directory.
It gives each run a `TMPDIR` 27 bytes past `XDG_RUNTIME_DIR`, so it refuses an `XDG_RUNTIME_DIR` longer than 23 bytes before its first run, and says how to start it instead.

## Give the commands of a run their tools and variables

A command of a run finds the tools of the shell that started the run, so start a run from the devenv shell.
The hook of the `devkit` plugin hands that PATH over when the session starts.
Without the hook a command has only the PATH that its shell starts with, on NixOS the system's, because the sandbox hides the file through which a session hands its PATH to its commands (measured on Claude Code 2.1.283).
With it a command finds `git`, `python3`, `ruff` and the commands of the baseline, and nothing that the devenv shell lacks.
In a case that resumes a recorded session, Claude Code gives the hook an environment file in the directory of a new session, while the commands read the directory of the session that the run resumes (measured on Claude Code 2.1.322 and 2.1.325).
So the hook writes its file into the directory of the session that its input names, and the case `resumed-shell-command-finds-a-devenv-tool` fails when it does not.
Only a session in print mode that resumes the path of a history file, as the harness does, misplaces the file.
One that resumes a session ID, and an interactive session that resumes an ID or a path, give the hook the file of the resumed session (measured on Claude Code 2.1.325).
An agent that misses a tool may run one it finds in the Nix store, which no lock file of this repository pins, so a tool that a case needs goes into `packages` in `devenv.nix`.
A case that does not load the `devkit` plugin, as a case of `writing`, runs without the hook.
No other variable of the devenv shell reaches a run, `LYNGON_MISTAKES_MAX_AGE_DAYS` included, and the harness passes a variable of a case on only when its name starts with `EVAL_`.
A case whose commands need a variable names it with the prefix `EVAL_EXPORT_` in its frontmatter, and the hook hands it to the commands without the prefix:

```yaml
env: { EVAL_EXPORT_LYNGON_MISTAKES_MAX_AGE_DAYS: "365" }
```

A case whose commands would reach a service outside the run, such as a forge through `gh`, gives them a stand-in instead.
Its scaffold script copies the stand-in into the working directory, and the variable `EVAL_PREPEND_TO_PATH` names that directory, relative to the working directory, for the hook to put in front of the PATH:

```yaml
env: { EVAL_PREPEND_TO_PATH: ".git/forge/bin" }
```

The cases of `build:live-mutation`, those of `build:pull-request` but `pull-request-body`, and the case `add-skill-finishes-a-planned-change` run `forge/gh` of the case `pull-request-says-it-met-nothing` this way.
It answers the commands that filing an issue and opening a pull request take, for the repository that the scaffold script writes into `.git/forge/repository`, such as `acme/orders`, and records both under `.git/forge`, where the graders read them.
The scaffold script of `pull-request-body` seeds the working directory as that case does and then puts a `gh` of its own in its place, one that is not signed in, so that the forge has no tool the run can use.
Without a stand-in, a command of a run finds whichever `gh` the PATH holds.

## The working directory of a run holds devices of the sandbox

The sandbox of a run puts a character device at each protected path of the working directory that holds no file.
A run on Claude Code 2.1.332 held 12 at the root, such as `.bashrc`, `.gitconfig`, `.mcp.json` and `.vscode`, and 12 under `.claude/`, such as `.claude/settings.json` and `.claude/skills`.
Where a seed made one of the paths a file or a directory, the sandbox puts no device there (measured in one run, for `.mcp.json`, `.vscode` and `.claude/skills`).
git lists each device as untracked and fails to add it, so `git add -A` ends with status 128 (measured in 3 runs), and so does `git add .` (in one):

```text
error: .bash_profile: can only add regular files, symbolic links or git-directories
fatal: adding files failed
```

`git add` with the path of a file or of a directory works (measured in 5 runs).
So whatever stages in a run stages by path.
A case whose agent has to commit tells it so in the prompt, and a script that a case hands to a run names what it adds.
A seed script may stage everything: in 2 of 2 runs that listed the status, each device was untracked after a seed that had run `git add -A`, and no file of the seed was.
That fits a seed that runs before the sandbox puts the devices there, which no run measured.

## A run cannot lock `.git/config`

The sandbox of a run binds `.git/config` read-only and a read-only device at `.git/config.lock` (read from the mounts of a live run on Claude Code 2.1.321).
So git cannot take the lock on `.git/config`, and `git push -u` pushes the branch, fails to record its upstream and exits 0:

```text
 * [new branch]      feat/brevity -> feat/brevity
error: could not lock config file .git/config: File exists
error: unable to write upstream branch configuration
```

That error in the trace of a run comes from the harness, not from the agent, so no grader depends on `git push -u` printing nothing or on an upstream being recorded.
No setting in a seed avoids it, because git takes the lock even when `.git/config` already records that upstream.
The same binds reproduce it outside the harness, in an empty directory, with `$devkit` the root of a checkout of this repository:

```sh
bash "$devkit/plugins/devkit/evals/add-skill-finishes-a-planned-change/seed-workspace.sh"
git switch -c feat/brevity origin/main
git commit -q --allow-empty -m probe
bwrap --bind / / --dev /dev --proc /proc --ro-bind "$PWD/.git/config" "$PWD/.git/config" --ro-bind /dev/null "$PWD/.git/config.lock" git push -u origin feat/brevity
rm .git/config.lock
```

The last command deletes the empty file that bwrap leaves behind as the mount point of the device.

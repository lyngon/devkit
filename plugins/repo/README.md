# repo

Repository setup and package creation for Lyngon.

## Skills

- `/repo:init`: interview the owner about purpose, audiences, stack and constraints, then create or adopt the steering documents and the other standard repository files.
  Works on empty repositories and on existing ones.
  User-invoked only.
- `/repo:add-package`: create a package in the directory its kind decides (`apps/`, `libs/`, `contracts/`, `tools/`, `infra/`), with its files, and register it in its workspace and devenv.
  Agents invoke it on their own whenever a package is needed.

## Hooks

- `SessionStart` and `UserPromptSubmit` (`hooks/session-start.sh`): at session start, in a working tree whose root `devenv.nix` sets `lyngon.structure.enable = true`, prints `hooks/session-start-structure.txt`, which says to create every package with `/repo:add-package`, that an app holds main, wiring and config and no logic, and that a file under `generated/` or `vendor/` is never edited by hand.
  It then fetches `origin` with pruning, for at most 10 s, and adds a line for each of these cases:

  - The fetch failed or got no answer in time. The line gives git's reason, and the lines after it count what the last fetch saw.
  - The current branch is behind its upstream. The line gives the count and `git pull --ff-only`.
  - The upstream of the current branch no longer exists, as after GitHub merges its pull request and deletes the branch.
  - The local default branch is behind the default branch of `origin`, and another branch is current. The line says to start every new branch from the default branch of `origin`.
  - It deleted local branches whose changes the default branch of `origin` already holds. The line names each branch with its last commit, which `git branch <branch> <commit>` restores.

  Otherwise it prints nothing.
  The default branch of `origin` holds a branch's changes when merging the branch into it changes nothing, as for a branch left at an older commit of it.
  It also holds them when `git cherry` finds a squash of the branch among its commits since the merge base, as when a later change conflicts with the branch's squash merge.
  The local default branch always stays, and git refuses to delete a branch that a worktree has checked out (a locked or missing worktree included), rebases or bisects.
  The tests stop 5 s after the fetch, and a branch left untested waits for a later session start.
  Measured on 2026-11-17 with git 2.54, `git cherry` took 80 to 150 ms for a squash 150 to 300 commits behind in the devkit and another small clone, and 39 s for one 1,390 commits behind in nixpkgs.
  Its timeout in `hooks/hooks.json` is 20 s, so a remote that never answers and a test that never ends still leave the hook time to say so.
  When no ignore rule covers `.claude/worktrees/`, where Claude Code creates a session's worktrees, it adds `/.claude/worktrees/` to `info/exclude` in the clone's common git directory, which every worktree of the clone reads and git does not track.
  A repository set up before `/repo:init` wrote that line into `.gitignore` has no such rule.
  The lines about which devkit skills to invoke come from the `conventions` plugin's hook.

  The structure text and the lines about the current branch and the local default branch describe the working tree the hook runs in, not `CLAUDE_PROJECT_DIR`, which stays at the tree the session was launched in after `EnterWorktree`.
  A resumed session runs `SessionStart` in the tree it was launched in and enters its worktree only after that, so a resume fetches and deletes branches but holds those lines back.
  The session's next `UserPromptSubmit`, which runs in the tree the session works in, prints them, and later prompts print nothing.
  A `/compact` submits no prompt, so when a resumed session compacts first, the compaction's `SessionStart` prints them instead.
  The hook records a resumed session under `$CLAUDE_PLUGIN_DATA/resumed-without-tree-lines/` until its first prompt, and a resume forgets every session resumed more than a week ago that never got one.
  Headless sessions on Claude Code 2.1.325 (the Nix package) and 2.1.326 (the binary of the VS Code extension) showed this on 2026-11-18.
  In a `--worktree` session resumed from its launch tree, `SessionStart` ran in the launch tree, and `UserPromptSubmit` ran in the worktree once every `SessionStart` hook had ended.
  A compaction after `EnterWorktree` or after such a resume ran `SessionStart` in the worktree, with `CLAUDE_PROJECT_DIR` at the launch tree.

### The devenv environment in a session

Claude Code captures its environment once, at start, so without help the packages and variables of `devenv.nix` are missing from the agent's Bash commands, or stale after a change.
`hooks/export-environment.sh` gives each Bash command, a subagent's included, the devenv environment of the working tree the command starts in.
That tree is the nearest directory at or above the command's directory that holds both `.git` and `devenv.nix`.
So a linked worktree is a tree of its own, and a repository without a `devenv.nix` inside a tree belongs to that tree.

- `SessionStart`: writes lines to `$CLAUDE_ENV_FILE`, which Claude Code runs before every Bash command.
  The lines find the command's tree and source the environment that this session keeps for it, under `$CLAUDE_PLUGIN_DATA/sessions/`.
  The hook then evaluates the tree the session starts in.
  It exports through `direnv export bash` when direnv has allowed `.envrc`, and otherwise from `devenv direnv-export`, keeping only the variables the devenv shell adds or changes.
  When the environment names the baseline's `agent-identity` command, it also appends the lines that make the session's agents act on GitHub as a GitHub App, and passes the command's message to the session as context; the devkit's `devenv/agent-identity.md` explains the rest.
  When that command fails, the hook appends lines of its own in their place, which shut `gh` and git for the session's Bash commands.
  They set a `GH_TOKEN` that GitHub rejects and add three `GIT_CONFIG_` entries after the ones that the shell of a Bash command already holds: a `credential.helper` without a value, which empties git's list of credential helpers for every host, a `credential.helper` that is a shell function and answers quit, and `protocol.ssh.allow` set to `never`.
  They name no server, because the command that knows which server is GitHub is the one that failed.
  So in that session git gets no credentials for any host, GitHub or not, and opens no ssh connection.
  The context says so, and ends with what the command printed.
  The hook reads the command's path from the variable `LYNGON_AGENT_IDENTITY` after it has applied the tree's environment on top of its own.
  So in a session whose process inherited the variable, as a session that a command of another session starts does, the hook runs the inherited command for a tree whose environment names none.
  That is the wanted behaviour, because an agent that an agent started stays an agent, and with the inherited command the nested session gets a token of its own that is renewed, where a session start without lines leaves it the inherited token, which nothing renews.
  The inherited command belongs to the repository whose devenv built it and holds that repository's `lyngon.agentIdentity.enable`.
  So a nested session in a repository whose devenv does not import the baseline can get the identity of an App that is installed on that repository, which is inferred from the hook's code and was shown by no real session.
  `hooks/tests/hooks.sh` holds that the hook runs the inherited command with `session --root` and the tree, with a stub `devenv` and a stand-in command.
  That check goes through the hook's own import of `devenv direnv-export`, and the path through `direnv export bash` is not measured.
  A session start can also write no line about an identity: the command printed none, neither the environment nor the session's process names a command, the evaluation failed, the hook exported no environment, or the hook died.
  When it exits, the hook then reads two facts about the session's process, apart.
  The first is the git identity that the process inherited.
  The hook reads it from the shape of the lines that `agent-identity` writes and of the lines that the hook itself writes when that command fails, also when sessions stack them, and not by git's rule for the helper that it asks.
  Among the `GIT_CONFIG_` entries below `GIT_CONFIG_COUNT`, it reads those whose key is `credential.<server>.helper`, where the server is `GITHUB_SERVER_URL` without its trailing slashes, or `https://github.com`, and those whose key is `credential.helper`, under which the hook's own lines put their helper.
  It takes the first helper after the last empty entry among them, which is where those lines put theirs, and takes none where no empty entry among them precedes a helper.
  git builds its list of helpers from every key that matches the URL, so variables of another shape can make git ask another helper than the one the hook takes.
  The hook reads the count as git does, in base 10 after spaces, a plus sign and zeros, and reads no count of 1000 or more.
  A helper of the form `!<command> git-credential --installation ...`, under a bot (`<slug>[bot]`) as `GIT_AUTHOR_NAME`, is an App's.
  A helper `!<command> git-credential` without options is one that refuses.
  The helper of the hook's own lines ends in the word `git-credential` too, so the hook reads it as one that refuses.
  The second fact is `GH_TOKEN`.
  It is rejected when it holds one of the two values that the agent identity writes and that GitHub rejects, `agent-identity-unavailable` and `agent-identity-failed`, it is none when it is unset or empty, and it is another value otherwise.
  The process holds such a helper or a rejected value only when a command of another session started the session, since an identity's lines reach Bash commands and never a session's process.
  The two facts choose the context:

  | git | `GH_TOKEN` | The context |
  | --- | --- | --- |
  | An App's helper | Another value | Names the bot, and says that `gh` uses the inherited token, which nothing renews |
  | An App's helper | Rejected | Names the bot, and says that `gh` cannot reach GitHub |
  | An App's helper | None | Names the bot through git only, and says that `gh` uses another login, an inherited `GITHUB_TOKEN` or the one stored on the machine, which may be the operator's |
  | A helper that refuses | Rejected | Says that agents cannot reach GitHub |
  | Neither helper | Rejected | Says that `gh` cannot reach GitHub, and that git uses the operator's own credentials |
  | Every other pair | | The command's message, the line "agents act on GitHub as you, the operator" after a failed evaluation, and no line elsewhere |

  Each line of the first five rows says why the start set up no identity of its own, and takes the place of the command's message.
  For a hook that died because one of its commands failed, the reason is its exit status.
  For a hook that ended before it finished in another way, as when a signal ends it, the reason says that and no more.
  With such a line to give, the hook that died exits 0, which Claude Code's hooks reference calls the intended exit code of a hook that prints JSON.
  A hook that a signal ends keeps the status of the signal.
  It can also end before it prints.
  On 2026-12-12, under bash 5.3.15, with one SIGHUP to its process group it printed no context in 27 of 40 runs, and with one SIGTERM in 0 of 40.
  On 2026-12-12, one session without a login on Claude Code 2.1.337 also took the context of a session start hook that exited 1 and of one that exited 2, and the hook does not rely on that.
  On the same day, in three such sessions, that version ended a session start hook at its timeout with SIGTERM and dropped the context that the hook printed as it ended.
  Those sessions ran a stand-in hook.
  That a session gets no line when this hook runs into its timeout is inferred from them, not measured.
  In a session that the operator started, a hook that dies gives no context and keeps its exit status.
  The hook therefore knows the shape of the lines that `agent-identity` writes for an acting App and for a closed door, and the devkit's `devenv/tests/agent-identity.sh` runs the command's real lines through the hook.
  It also knows the shape of its own lines for a failed command, and `hooks/tests/hooks.sh` starts the hook again from a shell that read them.
  A startup or a resume drops the environments of the session's earlier process, because each one builds on the environment of the process that evaluated it.
  A compaction or `/clear` keeps them.
  It also deletes the environments of every session whose last start is more than a week old.
- `PreToolUse` on `Bash` and `Monitor`: evaluates the call's tree when this session has no environment for it yet, or when a watched file changed, appeared or went away since the last evaluation.
  The watched files are the root devenv files and every file under the tree that the last evaluation read, so a package's `devenv.nix` is watched too.
  The command waits for the evaluation and runs with its result.

When an evaluation fails, commands in the tree keep its previous environment, or run without one when it had none, until a watched file changes.
The hook says so on stderr and, before a command, in the session's context; it never fails the session or the command.
After a failed evaluation at a session start, the context holds an "Agent identity:" line instead, because that start wrote no identity line.

The hook evaluates before each command, and not on `CwdChanged` or `FileChanged`, because Claude Code fires no `CwdChanged`, `FileChanged` or `SessionStart` hook when a session moves between trees.
`CLAUDE_PROJECT_DIR` stays at the tree the session started in, while a `PreToolUse` hook runs in the directory of the call.

Verified on 2026-11-14 in headless sessions (`claude -p`) in a scratch repository with a minimal `devenv.nix`, with devenv 2.4.0, on Claude Code 2.1.321 (the Nix package) and 2.1.323 (the binary of the VS Code extension):

- `printenv DEVENV_ROOT` printed the tree it ran in after `EnterWorktree`, after `ExitWorktree`, in a `--worktree` session, in a resumed session that moved back into its worktree, in a `Monitor` command and in a subagent's command in a worktree.
- In 36 such sessions, with 214 hook events, no `CwdChanged` or `FileChanged` hook fired, and the `SessionStart` hook of every resumed worktree session ran in the launch tree.
- When a worktree's `devenv.nix` broke between two turns, the next command there ran without the devenv environment, and the model quoted the hook's message word for word.
- The hook took 16 to 32 ms before a command when nothing had changed, 172 to 303 ms to evaluate a tree devenv had evaluated before, and 4.5 to 6.3 s for the first evaluation of a new worktree, the slowest while a `devenv test` ran beside it.

### The tools of the plugins' hooks

Claude Code runs every hook with the environment of the session's process, and the environment that `hooks/export-environment.sh` gives Bash commands never reaches a hook.
Except for `hooks/export-environment.sh`, which runs three programs more, a hook that a plugin ships runs only bash and the tools of the baseline option `lyngon.scriptTools`, so it needs them on the PATH the session started with.
By default those tools are `python3`, `pygmentize`, `shfmt`, `git` and the programs of `coreutils`, `gnugrep`, `findutils` and `gnused`.
`hooks/export-environment.sh` takes `devenv` and `direnv` from the same PATH.
Without `devenv`, it exports no environment.
Without `direnv`, it exports from `devenv direnv-export`.
At a session start, it also runs the command that the variable `LYNGON_AGENT_IDENTITY` names, in the devenv environment or, where that names none, in the session's process.
The commands that a script runs for the repository, such as the `tofu` of a live mutation, come from the repository's shell.
Without `python3`, no Python hook of any plugin runs, and Claude Code treats each failed start as a non-blocking error and runs the call as if the hook did not exist.
The `build` plugin's guard on OpenTofu commands that write is one of those hooks.
Without `shfmt`, the `build` plugin's guard on OpenTofu commands refuses each command that names `tofu`, since it cannot parse a shell command.
Without `pygmentize`, the `build` plugin's guard on the comment auditor refuses the auditor every edit inside a repository, since it cannot tell comments from code.
Without `git`, `hooks/session-start.sh` does not fetch `origin` and does not say when a branch is behind or its upstream is gone.
It also adds no `/.claude/worktrees/` line to `info/exclude`, and deletes no local branch whose changes the default branch of `origin` already holds.
Without `git`, the `build` plugin's hook on the status marker sends back every message that ends with `🏁 Session complete`, since it cannot show that the checkout holds nothing that `origin` lacks.
Without `cat`, `hooks/session-start.sh` and `hooks/export-environment.sh` stop where they read the hook input, before they do anything else.
So the first does nothing, and the second sets up neither the devenv environment nor an agent identity for Bash commands.
The `conventions` plugin's hook then prints no line on when to invoke the conventions skills.
Without `grep`, `hooks/session-start.sh` does not print the structure text.
`hooks/export-environment.sh` cannot read what `direnv status` prints, so it exports from `devenv direnv-export` also where direnv has allowed `.envrc`.
Without `find`, `hooks/export-environment.sh` stops at every session start before it writes `$CLAUDE_ENV_FILE`, so it sets up neither the devenv environment nor an agent identity for Bash commands.
`hooks/session-start.sh` stops at a resume before it records the session and before it deletes a branch, so the first prompt after the resume prints no line about the working tree.
Without `sed`, `hooks/export-environment.sh` stops when an evaluation fails in a tree that it evaluated before.
It then does not tell the session, and it evaluates again before the next command.
One run for each of `cat`, `grep`, `find` and `sed` on 2026-12-13, on a PATH without the package of that program, showed what `hooks/session-start.sh` and `hooks/export-environment.sh` then do.
Two runs of the `conventions` plugin's hook on the same day, one on a PATH without `coreutils` and one with every program of `coreutils` except `cat`, printed no line.
The missing agent identity, the branches that a resume leaves and a session start of `hooks/export-environment.sh` other than a startup were not run, and follow from the line where the hook stops.

`hooks/script-tools-on-hook-path.sh` is a `SessionStart` hook that runs on bash alone, so it still runs when those tools are missing.
In a session that starts in a working tree with both `.git` and a `devenv.nix`, at or above the launch directory, it looks for `python3`, `shfmt`, `pygmentize` and `git` on its PATH, and for `cat`, `grep`, `find` and `sed`, one program of each of the other four packages.
When one is missing, it names it, says what goes without it and how to start a session that has it.
When `python3` is missing, it leaves out what a Python hook does without another tool, since no Python hook runs.
Its test takes each directory of the baseline's script tools off the PATH in turn, and fails when the hook then names no program of that directory.
So a tool added to `lyngon.scriptTools` needs a row in the hook's table.
It gives that text twice:

- As `systemMessage`, which the CLI shows to the operator at start, after `SessionStart:startup says:`.
- As context for the model, with the instruction to tell the operator in its first reply.
  As far as its code shows, the VS Code extension shows no hook's message.
  Its stream carries the message only inside the `hook_response` event, and the code of its panel (2.1.325) never names that event.

Verified on 2026-11-17 in headless sessions on haiku, in a scratch repository with a `devenv.nix`, on Claude Code 2.1.322 (the Nix package) and 2.1.325 (the binary of the VS Code extension).
With a PATH of the system and user profiles, which hold neither tool, the model quoted the hook's first sentence word for word.
Run from the devkit's devenv shell, the hook printed nothing and the model answered that no such sentence was in its context.
An interactive session on 2.1.325 under `script` showed the message on screen.

#### How a session gets the devenv environment

From the CLI, a session has the environment of the shell it starts from, so start it in `devenv shell` or in a shell where direnv has loaded `.envrc`.

In VS Code, open the repository from such a shell:

```sh
code .
```

Measured on 2026-11-17 on Linux, with VS Code 1.139.1, the Claude Code extension 2.1.322 and 2.1.325, and `mkhl.direnv` 0.17.0:

- The extension starts each session with the environment of the window's extension host, except the PATH.
  It takes the PATH from the output of `$SHELL -lic 'printenv PATH'`, which it runs when the first Claude Code panel of the extension host opens, and keeps it until the extension host stops (`resolveShellPath` and `shellPathCache` in its `extension.js`).
- A window's extension host starts with the environment of the `code` command that opened the window.
  Every VS Code session read in lyngon.com and in the devkit on 2026-11-15 and 2026-11-17 was in a window opened that way, and had `python3` and `shfmt` on its PATH.
- `mkhl.direnv` writes the result of `direnv export json` into the extension host's environment about a second after the extension host starts, and again when a file it watches changes, but only when the result differs from what is there.
  A session that starts after that gets the new variables, but still the PATH the extension read before.
  So after a change to the devenv files, the sessions of a window keep the earlier devenv PATH until the window is opened again from an updated shell.

One case comes from the code and was not observed.
In a window opened outside such a shell, as from a desktop launcher, a session gets the devenv PATH only when `mkhl.direnv` writes it before the first panel reads the PATH.
A session that loses that race has no `python3`, and this hook says so.
A new session in the same window does not help, since it gets the PATH the extension read already.

### One live session per working tree

Two live sessions in one working tree change its `HEAD`, its index and its files under each other.
`hooks/one-session-per-tree.py` refuses a session's `Edit`, `Write`, `NotebookEdit`, `Bash` and `Monitor` calls in a working tree where a live session that started earlier works, busy or idle.
The refusal lifts once the later session has moved to a worktree of its own, or once the earlier one has ended, crashed or been killed.
Every other tool still runs, `Read`, `EnterWorktree` and `ExitWorktree` among them, and the earlier session, like a session alone in its tree, is never refused.
The decision and the options it rejected are in `docs/decisions/a-session-moves-to-its-own-worktree-when-another-works-in-its-tree.md` of the devkit.

- A working tree is the nearest directory at or above a directory that holds `.git`, so a linked worktree is a tree of its own.
  The call's tree is the one that holds the hook's working directory, and another session's tree is the one that holds the working directory of its process, `/proc/<pid>/cwd`.
- Claude Code keeps one file for each live session in `${CLAUDE_CONFIG_DIR:-~/.claude}/sessions/<pid>.json`, in a format it does not document.
  A file counts while its `pid` runs with the start time that its `procStart` records, field 22 of `/proc/<pid>/stat`.
  So the file that a crashed or killed session leaves behind stops counting, and so does one whose pid a new process took.
- The hook's own session is the nearest process above it with a file that counts.
  Claude Code starts a hook as a child of the session's process.
- Of two sessions, the earlier is the one with the smaller `procStart`, then the smaller pid.
  A resumed session runs in a new process, so it is the later one.
- The refusal names each earlier session in the tree, with its name, its pid, whether it runs in the CLI, headless or in VS Code, its terminal, and whether it is stopped, busy or how long it has been idle.
  The terminal is the device that field 7 of `/proc/<pid>/stat` numbers, found under `/dev/pts/` or as `/dev/tty*`.
  Whether a session is stopped, as after Ctrl+Z, comes from its process, state `T` in field 3, because a stopped session's registry file keeps the status it had before.
  It names the tree and what is checked out there, and says that the standing instructions ask for the move, which a paragraph of the `build` plugin's standing instructions does, since the descriptions of `EnterWorktree` and `ExitWorktree` tell the model to call them only when asked.
  When the task continues the work on that branch, the session asks the operator to close the other session.
  Otherwise it calls `EnterWorktree` without a name, so that Claude Code generates one, since a name in use enters that worktree and a session refused the shell cannot list the names in use.
  When `EnterWorktree` answers that the session is in a worktree session already, as it does after `--worktree` and after a resume into a worktree, the session first calls `ExitWorktree` with action `keep`, which leaves the worktree, and the other session's lock on it, in place.
- At `SessionStart` of a new session, when earlier sessions work in its tree, the hook names them as the refusal does, says that it refuses this session's edits and shell commands there, and says how to end each one.
  The CLI shows the `systemMessage` on screen, and VS Code does not, so the same text goes to the model as `additionalContext` with a request to tell the operator.
  A plain `kill` leaves a stopped process stopped with the signal pending, and after `kill -CONT` a stopped session of the CLI handled the signal and stopped again (2.1.321, issue 167), so the way out of a stopped job is `fg` in the shell that started it, then `/exit`.
  When that shell is on this session's terminal, the operator ends this session first.
  A stopped session without a terminal ends with `kill -KILL`, and a session that runs ends with `kill`.
  A resumed session runs `SessionStart` in the tree it was launched in and enters its worktree only after that (issue 158), so it gets these lines at its first prompt instead, from the `UserPromptSubmit` that runs in the tree it works in before the model replies, and later prompts get none.
  The hook records a resumed session under `$CLAUDE_PLUGIN_DATA/resumed-without-session-warning/` until its first prompt, and a resume forgets every session resumed more than a week ago that never got one.
  In a headless run on Claude Code 2.1.329 on 2026-11-24, a `--worktree` session resumed from its launch tree while another session sat idle in that worktree got these lines at its first prompt and quoted them.
- At `SessionStart`, when the registry holds no file for this session, the hook says so in one line that names the registry's directory.
  The check then lets every call run, as `docs/decisions/the-session-check-fails-open-when-the-registry-is-unreadable.md` of the devkit decides.

Like every Python hook, the check runs only in a session whose process has `python3` on its PATH, as a session started from the devenv shell has, because Claude Code gives a hook the environment of the session's process and nothing that `CLAUDE_ENV_FILE` adds (issue 156).

Verified on 2026-11-15 on Claude Code 2.1.321 (the Nix package) and 2.1.323 (the binary of the VS Code extension), in headless sessions on haiku in scratch repositories, with `--permission-mode default`, only `EnterWorktree`, `ExitWorktree` and `Bash(sleep:*)` allowed, and prompts that name no worktree:

- With an earlier session idle in the main checkout, the later session's first `Bash` call there was refused, the session called `EnterWorktree`, and its next `Bash` call ran in the new worktree, in 15 of 15 runs over the drafts of the refusal, 4 of them with the final text.
  After a `kill -9` of the earlier session, a third session's `Bash` call in the main checkout ran.
- With two sessions in one `--worktree` worktree, which the second opened by the same name, `EnterWorktree` refused the later session as already in a worktree session.
  It called `ExitWorktree` with `keep`, then `EnterWorktree`, and its `Bash` call ran in the new worktree, in 4 of 4 runs with the final text.
  The shared worktree kept the earlier session's lock.
- Without the paragraph of the standing instructions, the later session in the shared worktree moved in 0 of 2 runs, and said that the refusal's claim did not match its `CLAUDE.md`.
  With a paragraph that named only `EnterWorktree`, it stopped in 1 of 8 runs, because the description of `ExitWorktree` says to call it only when asked.
- With a name of its own, `EnterWorktree` entered a leftover worktree of the same name in 5 of 6 runs, so the refusal asks for no name.
- The check took 59 to 168 ms before a call, median 72 ms over 85 calls, about 19 ms of it the start of `python3` and about 15 ms the import of `dataclasses`.
- A copy of the registry entry of a live VS Code session on 2.1.325 gave the refusal that names it as a VS Code session idle for 17 h 26 min.

Verified on 2026-11-18 on Claude Code 2.1.322 (the Nix package), in interactive sessions started from zsh on pseudo-terminals, in a scratch configuration with no login, so that no session reached the model (issue 167):

- Of two `claude --worktree held` started from one shell, the first suspended with Ctrl+Z, the second showed before its first prompt that the first, a CLI session on its terminal, was stopped, and how to end it.
- `/exit` in the second session, `fg` and `/exit` with "Keep worktree" in the first left no process, no registry file and no worktree lock.
- `kill` of a session that ran on another terminal ended it and removed its registry file, and left its worktree lock, which named the dead pid.
- `kill` of a stopped session on another terminal left it stopped, and `kill -KILL` ended it, leaving its registry file and its worktree lock.

## Install

Part of the `all` bundle, which a Lyngon repository installs whole:

```sh
claude plugin marketplace add lyngon/devkit
claude plugin install all@lyngon --scope project
```

# Lyngon devkit

The shared foundation for software development at Lyngon: the reusable pieces a repository needs to work the Lyngon way.

The Lyngon way is opinionated, and this repository exists to make those opinions cheap to follow and hard to drift from.

## The Lyngon way

- Dependencies come from [`devenv`](https://devenv.sh/) and [Nix](https://nixos.org/), never from a global install.
- A repository that adopts the structure is laid out by package kind (`apps/`, `libs/`, `contracts/`, `tools/`, `infra/`), even with one package, and a package is created with a skill, never by hand. See [STRUCTURE.md](shared/STRUCTURE.md)
- A workflow in which a prompt or an issue comes in and proof and a pull request come out, built on [pstack](https://github.com/cursor/plugins/tree/main/pstack) and [Matt Pocock's skills](https://github.com/mattpocock/skills).
- The same set of git hooks run everywhere and are never disabled to make a commit pass.
- `INTENT.md`, the rule files under `.claude/rules/`, `CONCEPTS.md` and decision records carry purpose, principles, terms and decisions, in that division and no other.
- Agents apply named principles with judgment. The organization's principles come from the `principles` plugin and are never copied into a repository.
- Work is reviewed on its pull request, which the agent opens without asking, and not commit by commit. Nothing else waits for approval unless the owner asked for a gate.
- A pull request lands as one commit, with its title as the subject in Conventional Commits form and its body as the message under seven fixed headings, where Scope ends with a line that names each issue and pull request for a problem the work met on the way, whether or not the change caused it, or says it met none; `check-pull-request` checks both, locally and in CI, and commits on the branch are free-form.
- A repository can override a baseline value with a comment saying why; it cannot opt out of the baseline.

## The pieces

- A Claude Code plugin marketplace: one plugin per concern, with in-house skills and vendored third-party skills side by side, plus pinned third-party plugins. Everything third-party was read by a named person at a recorded commit.
- A shared `devenv` module (`lyngon/devenv`) that gives every repository the same git hooks, languages and `check-pull-request` command, and the tools that the scripts of skills run.
  It writes `.mcp.json` with the devenv MCP server only for a repository that sets `lyngon.mcp.enable = true`, because each Claude Code session then starts a server of its own.
  It gives the agents of a Claude Code session a GitHub App as their identity, which [devenv/agent-identity.md](devenv/agent-identity.md) explains how to set up.
- A set of shared documents behind both, in `shared/`.

Other kinds of reusable pieces may join; the test is that they are used by more than one repository.

Every third-party skill was read by a named person at a recorded commit before it got in.

## Intent

What this repository is for, for whom, and what done means is in [INTENT.md](INTENT.md).

## Layout

```text
.
├── .claude-plugin/
│   └── marketplace.json    the marketplace manifest
├── plugins/
│   ├── all/                the bundle every Lyngon repository installs
│   └── <concern>/          one plugin per concern, in-house and vendored skills side by side
│       ├── .claude-plugin/plugin.json
│       ├── LICENSE-<upstream>  link to the license of an upstream whose text the plugin holds
│       ├── evals/<case>/   an eval case: prompt.md, its graders and the files a run starts with
│       └── skills/<name>/  a skill, in-house or vendored
├── catalog/
│   ├── <plugin>.md         provenance record for every pinned third-party plugin
│   └── vendored/
│       └── <upstream>.md   provenance record for everything vendored from one upstream
├── shared/                 shared documents and upstream licenses, symlinked into the plugins that use them
├── devenv/                 the shared devenv module every Lyngon repository imports
├── scripts/                validation and generation run by git hooks and CI, and the eval comparison
├── .claude/
│   ├── CLAUDE.md           imports INTENT.md into every agent session
│   └── rules/              this repository's principles, one per file, loaded by path
├── docs/
│   └── decisions/          decisions about this repository that the code cannot show
├── INTENT.md               what the repository is for, for whom, and what done means
└── CONCEPTS.md             the terms used in this repository
```

## Flows

Every session starts with the standing instructions, which the hook of the `build` plugin prints: when to ask, how a change is branched, checked and handed over, when to read the principles and record a mistake, and when a session moves to a worktree of its own.
Under them the agent decides and acts, and invokes each skill whose trigger matches.
`/build:auto` with a task switches the mode on for that task, with its playbooks and its delegate, and only the operator starts it.
`/discover:approach` is the owner's gate on a design, and `/discover:brainstorm` writes nothing.
Every change ends with `build:pull-request`, which opens the pull request that the owner reviews and merges.

## Plugins

Generated from the marketplace manifest by `scripts/render-plugin-list.sh`; do not edit between the markers.

<!-- plugins:start -->
| Plugin | Skills | Description |
| --- | --- | --- |
| `all` | bundle of `repo`, `discover`, `build`, `writing`, `conventions`, `principles` | Every plugin a Lyngon repository uses, installed with one command. A bundle: it has no skills of its own. |
| `repo` | `/repo:add-package`, `/repo:init` | Set up or adopt a repository to Lyngon conventions (interview, INTENT.md, the agent file, README, CONCEPTS.md, decision records, devenv, git hooks) and create packages in the kind-first layout. |
| `discover` | `/discover:approach`, `/discover:brainstorm`, `/discover:domain-model`, `/discover:explanation`, `/discover:how`, `/discover:interview`, `/discover:why` | Discovery before building: toss ideas around without writing anything, settle a design with the owner in a relentless interview that writes CONCEPTS.md terms and decision records as they crystallise and ends at the owner's approval, find out how code works and why it is the way it is, or have both explained plainly. |
| `build` | `/build:architect`, `/build:arena`, `/build:auto`, `/build:benchmark`, `/build:clean-comments`, `/build:correction`, `/build:figure-it-out`, `/build:live-mutation`, `/build:pull-request`, `/build:review`, `/build:tdd`, `/build:work-trace` | How a change is built and handed over: the standing instructions in every session, a mode the operator switches on for one task with playbooks and a delegate that writes the code, bugs fixed test first, and the pull request as the one commit a change lands as. On request, a design sketched as competing candidates and built against the chosen one, several attempts at one task grafted into the best, and an adversarial review by reviewers on different models. For work no narrower skill fits, a phase list designed before the run and kept honest by a decision trail. A performance number vetted before it is reported, and the comments of a change cut to those the code cannot say. A correction is recorded in the mistake ledger, and a mistake that repeats becomes a check. |
| `devkit` | `/devkit:add-skill` | Maintain the Lyngon devkit itself: add third-party or new skills to the marketplace with vetting, provenance and placement by concern. |
| `writing` | `/writing:simpler`, `/writing:technical`, `/writing:unslop` | Prose quality: write technical documents to a standard that is understood on the first read, edit documentation, READMEs, posts and other non-code text so it reads as written by a person, and restate a message in plain words. |
| `conventions` | `decision-record` (agent-invoked), `documents` (agent-invoked), `markdown` (agent-invoked), `nix` (agent-invoked), `python` (agent-invoked), `shell` (agent-invoked), `typescript` (agent-invoked) | Organization-wide conventions, invoked by the agent before it works: one skill per language, and the rules for Markdown, decision records and the steering documents. |
| `principles` | `/principles:index` | The principles Lyngon agents apply with judgment: an index the agent reads before work that takes judgment, and one file per principle, vendored from pstack or written by Lyngon. |
| `skill-creator` | pinned, see [catalog/skill-creator.md](catalog/skill-creator.md) | Anthropic's skill authoring plugin: create, evaluate, improve and benchmark skills. Pinned; used by /devkit:add-skill to draft new in-house skills. |
<!-- plugins:end -->

## What a Lyngon repository looks like

A repository that adopts the structure is laid out by package kind, as defined in [shared/STRUCTURE.md](shared/STRUCTURE.md): entrypoints under `apps/`, libraries under `libs/`, cross-language interfaces under `contracts/`, repository-internal executables under `tools/`, and everything that references a deployable by coordinates under `infra/`.
Language is never a path segment.
A directory appears with its first package, so a one-package repository has `apps/<name>/` alone.
This is what `/repo:init` and `/repo:add-package` produce; the names are examples for one context, `orders`.

```text
my-service/
├── apps/
│   └── orders-api/             Python entrypoint: main, wiring, config; delivered as an image
│       ├── devenv.nix          tasks, hooks and processes for this package only
│       ├── README.md           what it is, how to run it
│       ├── INTENT.md           only when its intent differs from the root's
│       └── .claude/CLAUDE.md   imports INTENT.md when an agent works on the package
├── libs/
│   ├── orders/                 core library: domain and application; holds CONCEPTS.md
│   └── orders-postgres/        one adapter per technology
├── contracts/
│   └── orders-api/             schema, one generated library per language, conformance/
├── infra/
│   ├── modules/orders-api/     how the deployable is instantiated
│   └── environments/prod/      one root per environment, never a branch
├── docs/
│   ├── decisions/              decisions the code cannot show, one file each, named after the decision
│   ├── conventions/            repository-specific conventions too long for a rule file
│   └── TODO.md                 work the owner explicitly deferred
├── .claude/
│   ├── CLAUDE.md               imports INTENT.md into every agent session
│   ├── rules/                  this repository's principles, one per file
│   └── settings.json           registers the lyngon marketplace, enables all@lyngon and each member
├── .github/workflows/
│   ├── ci.yml                  runs devenv test
│   └── pull-request.yml        runs check-pull-request on the title and the body of a pull request
├── .vscode/extensions.json     recommends the direnv extension
├── .envrc                      loads the devenv shell through direnv
├── pyproject.toml              the Python workspace: explicit members, one uv.lock
├── ruff.toml                   every stable ruff rule, each ignore with its reason
├── devenv.yaml                 imports lyngon/devenv and every package's devenv.nix
├── devenv.nix                  lyngon.enable and lyngon.structure.enable, languages, hooks and tasks
├── secretspec.toml             declared secrets; values never enter the repository
├── INTENT.md                   why and for whom
├── CONCEPTS.md                 the terms
└── README.md                   how to use
```

And the way of working in it, in the order things happen:

- `/repo:init` once, to set the repository up or bring an existing one onto the baseline; it writes the Lyngon documents, the baseline and the workflow, and asks whether the repository adopts the structure.
- `/repo:add-package` whenever a package is needed; it decides the directory from the package kind, writes the package files and registers the package in its workspace. Agents invoke it on their own.
- `/discover:approach` when the owner wants to settle a design before anything is built; terms land in CONCEPTS.md and decisions in decision records as they settle, and the work waits for the owner's approval of the design file.
- A decision record only for a decision that passes the admission test in [DECISION-RECORD-FORMAT.md](shared/DECISION-RECORD-FORMAT.md), and only while the decision holds; a decision a check can carry becomes the check.
- `/discover:why` when a reason is needed: it answers from the decision records, the deleted ones included, and from git, pull requests and issues, and says what it found, what it inferred and what it could not find out.
- `/discover:how` when the question is how code works, and `/discover:explanation` to have a change or a subsystem explained plainly, from what `how` and `why` find.
- The standing instructions at the start of every session, from the hook of the `build` plugin: when to ask, how a change is branched, checked and handed over, when to read the principles and record a mistake, and when a session moves to a worktree of its own.
- `principles:index` before work that takes judgment; the agent then reads the file of each principle that applies. A repository's own principles are its rule files under `.claude/rules/`.
- Conventions come from the `conventions` plugin, whose session hook and skill descriptions tell agents to invoke them before working: one skill per language, and the rules for Markdown, decision records and the steering documents. Nothing is copied into the repository.
- `/build:auto` when the operator wants the mode for one task: a route to the playbook for its kind, a delegate that writes the code, and a reply whose every claim carries its proof. The agent never starts it.
- `build:tdd` for a bug with a cheap test path: the failing test is committed before the fix and kept.
- `/build:architect` when the operator asks for a design before code, `/build:arena` for several candidates at one task with the best grafted together, `/build:review` for an adversarial review by reviewers on different models, and `/build:figure-it-out` for work that no narrower skill fits, such as a large migration. The agent starts none of the four unasked.
- `build:work-trace` for long or unattended work, which keeps a trail of its decisions under `tmp/work-trace/`, named after the branch and never committed, `build:benchmark` before a measured performance number is reported, and `build:clean-comments` before a change goes to a pull request. The agent starts each of the three on its own.
- `build:correction` when the operator corrects the agent, a review finding is accepted or a change is reverted. A first occurrence becomes a file in the mistake ledger, `docs/mistakes/`, and a mistake that repeats becomes a check, or a rule file when no tool can decide it.
- `/writing:technical` when a document, a pull request description or a commit message is written or reviewed, and `/writing:unslop` before any prose is handed over.
- `build:pull-request` when a change is done and its full check passes: it pushes the branch, opens the pull request without asking and posts the branch's work trace on it.
- `devenv test` before every push; it runs every git hook on every file, and no hook is ever disabled to make it pass.
- `check-pull-request` before a pull request is opened, and again in CI whenever its title, its body or its branch changes; a body over the limit is shortened, and the limit is never raised to let it pass.

## Installing the plugins

A Lyngon repository installs `all`, the bundle of every plugin for development, see the table above.
Its members assume a Lyngon development repository (Nix, devenv, the baseline, the documents and the workflow) and each other, so they are installed together and never as a subset.
Among them, `build` carries the standing instructions, which say to commit, push and open pull requests without asking.
In the repository:

```sh
claude plugin marketplace add lyngon/devkit
claude plugin install all@lyngon --scope project
```

The plugins need Claude Code 2.1.321 or later, which runs a subagent's own subagent to its end, so that its report reaches the subagent that started it.
The skills rely on that wherever a subagent invokes `discover:how`, which starts subagents of its own.
Claude Code 2.1.283 runs such a subagent in the background and sends its report to the lead, and the subagent that started it hands back a turn that only says it is waiting (measured for issue 127).
No hook works around an older version: refusing a subagent's `Agent` call would take nested subagents away on every version.

Any other repository installs `writing` alone.
It assumes nothing about the repository it is installed in and needs no other plugin:

```sh
claude plugin marketplace add lyngon/devkit
claude plugin install writing@lyngon --scope project
```

## Adopting a repository

The steps are the same for an empty repository and for one that has grown organically; `/repo:init` tells them apart by the tracked files.

1. Install `all` as above.
2. Open Claude Code in the repository and run `/repo:init`.
   It interviews you, then writes INTENT.md, `.claude/CLAUDE.md`, README.md, CONCEPTS.md, decision records, devenv with the shared module imported, git hooks, CI, every package you named when the repository adopts the structure, and a `.claude/settings.json` that registers the marketplace and enables `all@lyngon` and each of its members by name.
3. `/repo:init` commits its work: one root commit on `main` in a fresh repository, a branch with a pull request in an adopted one.

In an existing repository, init shows a diff for every file it would touch, merges into an existing README.md instead of replacing it, and sorts an older `CLAUDE.md`, the lines of an agent file that are not imports, `AGENTS.md` and `docs/adr/` into rule files and decision records before it deletes them.

Colleagues who clone the repository get the marketplace registered as soon as they trust the folder.
Plugins are not installed for them automatically (Claude Code 2.1.195 and later); Claude Code reports them as not installed and shows the command.
The settings name every plugin: Claude Code does not count a plugin installed with the bundle as enabled when it checks what another plugin depends on (seen in Claude Code 2.1.278), so the settings do not rely on the bundle to enable its members.
One command still installs them all:

```sh
claude plugin install all@lyngon --scope project
```

To add a plugin outside the bundle to an adopted repository, such as a pinned one, `--scope project` writes it into the committed settings:

```sh
claude plugin install skill-creator@lyngon --scope project
```

## Versions and updates

A plugin has no `version`, because the commit is the version.
Claude Code gives a plugin that declares none the first 12 characters of the marketplace's commit as its version, when the marketplace is served from git.
Every commit to the default branch is therefore a new version of every plugin, including a plugin the commit does not touch.
What a repository learns of an update is the commits under the plugin's path, one for each pull request, and a breaking change is the `!` in the title of its pull request.
In a clone of this repository:

```sh
git log --oneline -- plugins/build
```

Only a pinned third-party plugin has a `version`, in its marketplace entry.

## Developing

Every tool comes from the devenv shell.
The shell is built from `devenv/`, the same baseline module other Lyngon repositories import (see `devenv/devenv.nix` for the consumer snippet).

```sh
devenv allow
devenv shell
```

Automatic activation: either `direnv allow` (uses `.envrc`), or add `eval "$(devenv hook zsh)"` to your shell configuration and skip direnv.
In VS Code, open the repository from a shell where that environment is loaded, because the Claude Code extension takes the PATH of its sessions, and so the tools of the plugins' hooks, from the environment the window started with:

```sh
code .
```

The VS Code extension `mkhl.direnv` brings later changes into the editor, but a Claude Code session keeps the PATH of its window.
The `repo` plugin's hooks export the current environment into each agent's Bash commands and refresh it when the devenv files change.

Run every check the way CI does:

```sh
devenv test
```

The commit hooks `validate-marketplace` and `validate-shipped-text` run on every commit and check a checkout of the index, so a commit passes or fails on what it holds, whatever lies untracked beside it.
Run by hand, as `devenv test` also runs them, they check the working tree, untracked files included.

Check the title and the body of a pull request the way CI does, with the body in a file such as `tmp/pull-request-body.md`:

```sh
PR_TITLE="feat(devenv): add a thing" PR_BODY="$(cat tmp/pull-request-body.md)" check-pull-request
```

It prints nothing when both pass.
The workflow `pull-request` runs the same command on every pull request.

A Claude Code session started from the devenv shell loads every plugin of this checkout, because the shell sets `CLAUDE_CODE_PLUGIN_DIRS` to its `plugins/` (read by Claude Code 2.1.280 and later).
For that session, each plugin there takes the place of the installed plugin of its name, and nothing is installed or registered.
`.claude/settings.json` declares the marketplace `lyngon` from GitHub, as every Lyngon repository does.
Claude Code keeps one registration of a marketplace per user, so a second source here would move it each time a session starts here or elsewhere, and each session would load the copies of whichever source held it last.
A session started outside the shell, such as from an editor that has not loaded it, gets the installed plugins, as in any other Lyngon repository.
The variable holds an absolute path, so a session started with `claude --worktree` loads the plugins of the checkout whose shell started it.

To see what a session started from the shell loads:

```sh
claude plugin list --json
```

It lists each plugin of this checkout as `<plugin>@inline`, with the scope `session` and an `installPath` under `plugins/`.

A nested `claude -p` that names a plugin with `--plugin-dir` also loads the copy of the same name from the variable, so start it without the variable:

```sh
env -u CLAUDE_CODE_PLUGIN_DIRS claude -p "<prompt>" --plugin-dir "<plugin directory>"
```

### Evals

An eval case is a directory `plugins/<plugin>/evals/<case>/` that holds a `prompt.md` and its graders under `graders/`.
Which changes owe one is in [a-skill-change-owes-an-eval.md](.claude/rules/a-skill-change-owes-an-eval.md).
Evals run on the author's machine and never in CI, and every run is a model call on the author's account.
The command that runs them is documented at <https://code.claude.com/docs/en/plugin-evals>.

Run the suite of a checkout from its root:

```sh
claude plugin eval . --no-publish --ablation none --trust-plugin --scaffold --allow-tools Write "Read(/$(pwd -P)/shared/**)"
```

Without `--no-publish` the command publishes its report to claude.ai.
`--ablation none` leaves out the arm that runs without plugins, and `--trust-plugin` answers the question whether to trust the checkout.
`--scaffold` runs the script of each case that seeds its working directory, as you and outside the sandbox.
A case lists the tools it wants in `allowed_tools`.
A gated tool, such as `Write` or `Bash`, is removed from a run unless `--allow-tools` grants it, and a grant holds for every case of the run.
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

A run starts in an empty working directory.
A case that needs files there keeps them under `workspace/`, next to a `seed-workspace.sh` that copies them in and a `case.yaml` that names the script as `context.scaffold_script`.
The script writes an agent file of the run, and the `INTENT.md` it imports, itself.
Kept under `workspace/`, the agent file would load into any session in the devkit that reads a file of the case, and `validate-documents` would hold the pair to the devkit's rules.
The harness looks for no case inside a case, so a `prompt.md` under `workspace/` is a file of the run, and `validate-marketplace` does not check it as a case.
Two cases that ask about the same files keep them once, and the script of the second copies the `workspace/` of the first.
The `case.yaml` holds `schema_version`, `name` and `context` and nothing else, since everything else of a case is in the frontmatter of `prompt.md`.
Its `name` is the name of the case's directory, and `validate-marketplace` fails another name and any other key.
`context.add_dirs` does not serve here: it lets a run read a directory of the case where it lies, and nothing tells the agent where that is (measured on Claude Code 2.1.283).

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
The compaction cases link nothing, so a run cannot read the files of the checkout that recorded their transcripts, and `mode-lost-is-reread` grades that the agent reads the mode's file before it edits, writes or delegates, at the path the summary names or the one the standing instructions name, with the Read tool or with a shell command.

A case proves a change only when it scores the same in every run, so write it to leave the model little room:

- Invoke the skill as a slash command when the case is about what the skill does. A trigger phrase tests the routing, and another skill may answer.
- Grade no call of the Skill tool in such a case, since the harness loads a slash command itself.
- Say in the prompt what the workspace is. A run starts in an empty directory, and an agent that expects code there stops to ask where it is.
- Seed a repository when the case needs one, also to have none matter. The sandbox writes a repository without commits into the run's home, so git takes an unseeded working directory for part of it, with `.aws/` and `.gitconfig` of the home untracked, and the build plugin refuses `🏁 Session complete` there (measured on Claude Code 2.1.329).
- Prefer a grader that no model judges.
- Leave to a judge only what no other grader can check. Whether a file was written is for `file_exists`. A rubric that also asked whether the reply announced one failed a reply that kept its list of ideas in chat, in 37 of 39 votes (measured on Claude Code 2.1.283).
- Grade the call that deletes a seeded file, not the file. A grader that targets a file that is gone fails whatever it looks for, and `file_exists` and the target `files` see only what the run created (measured on Claude Code 2.1.283).
- Grade the `Write` call too when no file may be written under the name of a seeded one. For `file_exists` a seeded file that was deleted and written again is no file the run created (measured on Claude Code 2.1.283).
- Grade the `Write` call of a file under a protected path, not the file. A run is in `dontAsk` mode, which refuses every `Write` to a path that <https://code.claude.com/docs/en/permission-modes#protected-paths> lists, whatever `--allow-tools` grants, and `/repo:init` writes four of them: `.claude/settings.json`, `.claude/CLAUDE.md`, `.vscode/extensions.json` and `.envrc`. A `tool_used` grader counts the refused call, and its input holds what the file would hold (measured on Claude Code 2.1.329). A run that is granted Bash wrote `.claude/CLAUDE.md` and `.envrc` through the shell, and the sandbox refused the other two, so a case whose agent writes them so measures another run than the one an owner starts.
- Give a claim a case of its own when a second route reaches the same end. A ledger file past the limit is deleted by the prune script as well as by the rule for a repeat, so the case of that rule seeds a file within the limit.
- List `Write` in a case that expects no file, and grant it to the run. Without the grant the agent has no tool that creates a file, so the grader cannot fail. A run prints `not granted` for a case that lists a tool the run lacks, unless `--json` names a file for its result (measured on Claude Code 2.1.283), and `compare-evals` repeats that line below its table.
- Grade an `Agent` call on its input, which is the input that the model wrote, also when a hook changed it before it ran (measured on Claude Code 2.1.283 and 2.1.299). A `tool_used` grader counts the calls that subagents make too, at every depth, and a call that a hook refused (measured in a headless session on Claude Code 2.1.283 and 2.1.322).
- Grade a commit of the agent in the run's repository on `.git/logs/HEAD`, with a `regex` on that file, not on its `git commit` call. Each commit in the working directory adds a line whose message starts with a tab and `commit:`, and the seed commit's message starts with `commit (initial):`. A subagent that commits in a worktree of its own writes that worktree's log instead (measured on Claude Code 2.1.283 for the working directory).
- Grade no count of turns. The trace holds one event of `"type":"result"` for each turn the agent ends, and an agent ends one to wait whenever a subagent or a command it needs runs in the background, as a subagent may whatever its call asks. `last_message` holds the text of the last turn only, so a grader on the reply sees nothing of an earlier turn (measured on Claude Code 2.1.283).
- When a judge's three votes agree and the score still moves between runs, the replies differ. Read a failing reply before changing the rubric.
- When the three votes of one run disagree, the rubric leaves the judge room. To find the clause, have the judge vote on that reply again, in a scratch case whose prompt asks the agent to repeat the reply word for word and whose graders are the clauses of the rubric, one each. Count only the runs whose `evidence` in the result is that reply, since the agent drops a line now and then.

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
A case that is new at head has no score at the base commit.
To see it fail first, commit the case before the change it proves and name that commit as the base.

While iterating, narrow both runs to one case, one run and a cheaper model:

```sh
compare-evals origin/main --allow-tools Write --case python-domain-value --runs 1 --model sonnet
```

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

When an eval cannot run, the pull request says so and makes no claim about the behaviour.

## Adding a plugin

1. Create `plugins/<name>/.claude-plugin/plugin.json` with `name`, `description` and `license`, and without a `version`.
2. Add skills under `plugins/<name>/skills/<skill>/SKILL.md`.
3. Add an entry to `.claude-plugin/marketplace.json`, also without a `version`; the commit is the version, and the validator refuses the field in both files.
4. Add it to the `dependencies` of `plugins/all/`, unless its marketplace category is `devkit`.
5. Run `devenv test`; it regenerates the plugin table above and fails until the change is staged.

A member of `all` declares no `dependencies` of its own.
It assumes a Lyngon development repository and every other member, so its text names their skills as `<plugin>:<skill>`, and `validate-shipped-text` fails a name that no skill has.
What it says about the structure goes under a `With the Lyngon structure` heading, unless the plugin is `repo` or `devkit`.
Only a skill of `conventions` sets `user-invocable: false`.
A skill that must work outside a Lyngon development repository goes into `writing`, whose text names no other plugin's skill and no term of such a repository.

## Adding third-party work

Run `/devkit:add-skill <name, URL or description>` from a Claude Code session in this repository; it finds, vets and installs, and refuses upstreams without a license.
By hand, the same policy: read every skill, command, agent and hook you are about to take, then pick one of two kinds:

- **Pin the plugin** when the upstream plugin is used whole and unmodified: add a marketplace entry with a 40-character `sha` and a `version`, and a record in `catalog/<name>.md`.
- **Vendor the skill** when only some skills are wanted or they must be rewritten to Lyngon vocabulary: copy the skill into the plugin for its concern, record it in `catalog/vendored/<upstream>.md`, the one record for everything taken from that upstream, and link the upstream license from `shared/LICENSE-<upstream>` into the plugin's root.

See [catalog/README.md](catalog/README.md) for both.

## License

Apache-2.0 for everything Lyngon wrote.
Vendored text keeps the license of its upstream, which sits in `shared/LICENSE-<upstream>` and is linked into the root of every plugin that holds text from that upstream.
That includes the format documents in `shared/` adapted from mattpocock/skills, under MIT in `shared/LICENSE-mattpocock`.
The records under `catalog/vendored/` say which text came from which upstream.

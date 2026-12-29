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
├── scripts/                validation and generation run by git hooks and CI, and the programs for evals
├── .claude/
│   ├── CLAUDE.md           imports INTENT.md into every agent session
│   └── rules/              this repository's principles, one per file, loaded by path
├── docs/
│   ├── conventions/        conventions too long for a rule file, such as how to write and run evals
│   ├── decisions/          decisions about this repository that the code cannot show
│   └── mistakes/           the mistake ledger, one file per mistake an agent made in this repository
├── INTENT.md               what the repository is for, for whom, and what done means
└── CONCEPTS.md             the terms used in this repository
```

## Plugins

Generated from the marketplace manifest by `scripts/render-plugin-list.sh`; do not edit between the markers.

<!-- plugins:start -->
| Plugin | Skills | Description |
| --- | --- | --- |
| `all` | bundle of `repo`, `discover`, `build`, `writing`, `conventions`, `principles` | Every plugin a Lyngon repository uses, installed with one command. A bundle: it has no skills of its own. |
| `repo` | `/repo:add-package`, `/repo:init` | Set up or adopt a repository to Lyngon conventions (interview, INTENT.md, the agent file, README, CONCEPTS.md, decision records, devenv, git hooks) and create packages in the kind-first layout. |
| `discover` | `/discover:approach`, `/discover:brainstorm`, `/discover:domain-model`, `/discover:explanation`, `/discover:how`, `/discover:interview`, `/discover:why` | Discovery before building: toss ideas around without writing anything, settle a design with the owner in a relentless interview that files the design as an issue and ends at the owner's approval, find out how code works and why it is the way it is, or have both explained plainly. |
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
The tree below is an illustration of what `/repo:init` and `/repo:add-package` produce, not their exact file set; the names are examples for one context, `orders`.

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
- `/discover:approach` when the owner wants to settle a design before anything is built; it files the design as an issue, or as a parent issue with one sub-issue per change, changes no tracked file, and the work waits for the owner's approval of that issue. The change that builds the issue writes its terms into CONCEPTS.md and its decisions into decision records.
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
- `build:pull-request` when a change is done and its full check passes: it pushes the branch, opens the pull request without asking and posts the branch's work trace on it, with the sketch of `build:architect` and the phase list of `build:figure-it-out` where the branch has them.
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
The settings name every plugin, because Claude Code enables a member of the bundle only by the member's own entry, and a colleague's first install of the bundle at project scope adds each entry that the settings lack (Claude Code 2.1.332).
Settings that named the bundle alone would come out of every colleague's install modified.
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

The commit hooks `validate-marketplace`, `validate-shipped-text` and `validate-graders` run on every commit and check a checkout of the index, so a commit passes or fails on what it holds, whatever lies untracked beside it.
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

The nested session inherits the agent identity of the session whose command starts it.
Where its own start sets up no identity, as in a scratch repository without `devenv.nix`, its git commands still act as that session's App, and its `gh` keeps the `GH_TOKEN` that it inherited, where there is one, which nothing renews.
When the nested session loads the `repo` plugin, its context names the bot ([devenv/agent-identity.md](devenv/agent-identity.md#know-the-limits)).

### Evals

The eval cases of a plugin lie under `plugins/<plugin>/evals/`, and which changes owe one is in [a-skill-change-owes-an-eval.md](.claude/rules/a-skill-change-owes-an-eval.md).
Evals run on the author's machine and never in CI, and every run is a model call on the author's account.
`compare-evals` runs them, and every start of it runs under a cost ceiling, 25 USD at list price unless `--max-cost-usd` names another.
Run the cases of one plugin at a base commit and on the working tree, and print the score of each case at both:

```sh
compare-evals origin/main --plugin conventions --allow-tools Write
```

Run the cases of that plugin at one commit, without the working tree:

```sh
compare-evals --at origin/main --plugin conventions --allow-tools Write
```

`--allow-tools` names each gated tool that a case of the plugin lists in its `allowed_tools`, which is `Write` alone for `conventions`.

A start that names no plugin and no case runs the whole suite, which only an owner starts.
By the estimate in [Compare a base commit with the working tree](docs/conventions/evals.md#compare-a-base-commit-with-the-working-tree), a comparison of the whole suite does not fit the default ceiling.

A case can go on from a recorded session, whose transcript it keeps as its history.
`make-eval-history` makes that history from the transcript of the recording.
It writes the paths of the recording machine as a run has them, drops the records that only the recording session needs, and lists what still looks like a machine or an account, for a person to read before the history is committed.
`update-eval-histories` writes into each history what the hooks print at head, and `devenv test` fails a history that it would change.
[Resume a recorded session](docs/conventions/evals.md#resume-a-recorded-session) says how to record a session and what a history owes.

[Writing and running evals](docs/conventions/evals.md) says how to write a case, how to run the suite by hand, how to narrow a start, what the ceiling of a start does, how to read what a start prints, how to run the whole suite, and how to prepare the machine for a run that grants Bash.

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

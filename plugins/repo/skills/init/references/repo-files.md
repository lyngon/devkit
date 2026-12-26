# Repository files

Templates and rules for the files the skill writes.
Replace every `{placeholder}`.
Do not leave template comments in generated files.

## What each document holds

The rules for the documents below are in the `conventions:documents` skill; invoke it before writing them.
This file holds the templates.

## INTENT.md

Written from the round 1 answers only.
Every section below is required.
Write no `## Priorities` section, whatever the interview said about priorities: it starts absent.

```md
# Intent

What this repository is for, for whom, and what done means.
It changes when the purpose changes, not when the plan changes.

## Product

**{Product name}** {one or two sentences: what it is and the problem it solves}.

## For whom

- Repository: {who reads and changes the repository}.
- Artifacts: {who consumes what it produces}.

## Done means

- {Two to four observable outcomes that mean the repository succeeded.}

## Failure means

- {The failure-in-a-year answer, as two to four observable outcomes.}

## Non-goals

- {Each non-goal from the interview, one line.}

## Horizon

{Throwaway, months, or years}. {One sentence on why.}
```

## .claude/CLAUDE.md

Init writes one line:

```md
@../INTENT.md
```

It imports the intent into every session.
An agent file holds only lines of the form `@../<name>.md`, each naming a Markdown file directly in the directory that holds its `.claude/`, and init writes no import but this one.
A principle goes into a rule file under `.claude/rules/`, never into an agent file.

A package with an `INTENT.md` of its own holds the same file, `<package>/.claude/CLAUDE.md`, with the same line, so that a session loads the package's intent when it works on a file of the package.
`add-package` writes it with the package's `INTENT.md`; in adopt mode, write it for each existing package that has one.
Write no other `CLAUDE.md` and no `AGENTS.md`.

## .claude/rules/

One file per repository principle that the interview settled.
Most repositories start with none: the organization's principles come from the `principles` plugin, and whatever a tool can decide becomes a hook in `devenv.nix` instead.

```md
---
paths:
  - "{glob of the files the principle concerns}"
---

# {The principle's name, in words}

{The statement, in one or two sentences.}

Why: {one sentence}.
```

Leave the frontmatter out when the principle concerns the whole repository.

## README.md

````md
# {Repository name}

{One paragraph: what it is.}

## Intent

What this repository is for, for whom, and what done means is in [INTENT.md](INTENT.md).

## Layout

```text
apps/{name}/       {one line}
libs/{name}/       {one line}
docs/decisions/    decisions the code cannot show
```

Packages are laid out by kind; see the Lyngon devkit's `STRUCTURE.md` for the rules.

## Getting started

Every tool comes from the devenv shell.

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

Claude Code registers the `lyngon` plugin marketplace from `.claude/settings.json` when you trust the folder.
The settings name every plugin; install them with:

```sh
claude plugin install all@lyngon --scope project
```

{Per-artifact usage or delivery instructions, from the delivery question.}

## Contributing

{Branching and review expectations if stated; otherwise omit the section.}

## License

{SPDX name}. See [LICENSE](LICENSE).
````

Write a `LICENSE` file only when the interview settled a license.
Do not pick one on the user's behalf.

## docs/TODO.md

Only when the user explicitly deferred something.

```md
# TODO

Deferred work the owner explicitly chose not to do yet.
One item per line, with the date it was deferred.

- {YYYY-MM-DD}: {item}
```

## .claude/settings.json

Committed, hand-maintained.
Registers the marketplace, which Claude Code adds for colleagues once they trust the folder, and enables `all@lyngon` and each of its members by name.
`build@lyngon` is among them, and its hook prints the standing instructions, so every repository this skill sets up adopts the Lyngon workflow.
Each member has its own entry, because the bundle's entry does not enable it.
With `all@lyngon` as the only entry and every member installed, a session loads no plugin of the marketplace and reports a dependency of the bundle as not installed (Claude Code 2.1.332).
Plugins are not installed for colleagues automatically (Claude Code 2.1.195 and later); Claude Code shows them the install command, and the README repeats it.
The README's install command names the bundle; it does not enumerate the members, which only these settings do.
The key under `extraKnownMarketplaces` must equal the marketplace manifest name (`lyngon`): Claude Code registers under the manifest name and the `@marketplace` suffixes in `enabledPlugins` must match it. Project marketplaces are applied once per Claude Code process start, after the folder is trusted.
`attribution` hides every line that names the agent's tool, because the agent identity is the attribution: an agent commits and opens pull requests as its GitHub App, and no commit message or pull request body names the tool.
Without `commit` and `pr`, Claude Code tells every session and subagent to add its `Co-Authored-By` trailer and its pull request footer, and each one has to weigh that against the rule.
`sessionUrl` set to `false` drops the link to the claude.ai session that Claude Code adds to commits and pull requests made from a web or Remote Control session (Claude Code 2.1.283 reads all three keys).
Every project install of a plugin rewrites this file with the top-level keys in Claude Code's own order and the keys it does not know last (Claude Code 2.1.283 and 2.1.319).
For the keys measured, that order is `$schema`, `env`, `attribution`, `permissions`, `hooks`, `enabledPlugins`, `extraKnownMarketplaces`.
Inside an object that Claude Code knows, such as `attribution`, the keys follow its order too, while the entries of `enabledPlugins` keep theirs.
A colleague's first project install of the bundle adds an entry for each member that `enabledPlugins` lacks, after the bundle's entry and in the order of the bundle's `dependencies` (Claude Code 2.1.332).
The template has its keys in Claude Code's order and an entry for every member, so an install leaves the committed file unchanged.
With the keys in any other order, every install leaves it modified, and without the entry of a member, an install of the bundle does.

```json
{
  "attribution": {
    "commit": "",
    "pr": "",
    "sessionUrl": false
  },
  "enabledPlugins": {
    "all@lyngon": true,
    "repo@lyngon": true,
    "discover@lyngon": true,
    "build@lyngon": true,
    "writing@lyngon": true,
    "conventions@lyngon": true,
    "principles@lyngon": true
  },
  "extraKnownMarketplaces": {
    "lyngon": {
      "source": {
        "source": "github",
        "repo": "lyngon/devkit"
      }
    }
  }
}
```

## .vscode/extensions.json

```json
{
  "recommendations": ["mkhl.direnv"]
}
```

## .gitignore baseline

Always present, before the stack-specific patterns from `devenv.md`:

```gitignore
# Agent scratch output. May be deleted at any time.
/tmp/
# Human experiments. May live for weeks, never committed.
/sandbox/

# devenv (generated or per-user)
.devenv*
devenv.local.nix
devenv.local.yaml
.pre-commit-config.yaml
.mcp.json

# direnv
.direnv/

# Claude Code per-user overrides (.claude/settings.json is committed)
.claude/settings.local.json
# Claude Code session worktrees
.claude/worktrees/

# Editors and OS
.DS_Store
.idea/
.vscode/*
!.vscode/extensions.json
```

## CI

GitHub Actions default; mirror the same steps for another host.
There are two workflows, each a file of its own.

`.github/workflows/ci.yml` runs the full check:

```yaml
name: CI

permissions:
  contents: read

on:
  push:
    branches: [main]
  pull_request:

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5
      - uses: cachix/install-nix-action@v31
      - uses: cachix/cachix-action@v17
        with:
          name: devenv
      - name: Install the devenv that devenv.lock pins
        run: |
          nix profile add --impure --expr '
            let
              lock = builtins.fromJSON (builtins.readFile ./devenv.lock);
              nixpkgs = builtins.fetchTree lock.nodes.nixpkgs.locked;
            in
            (import nixpkgs { }).devenv
          '
      - name: Run git hooks and tests
        run: devenv test
```

The `permissions` block gives every job a read-only token, whatever the default of the repository is.

The step that installs devenv takes it from the nixpkgs revision that `devenv.lock` pins, so write the step as it is, in both workflows.
A reference such as `nixpkgs#devenv` takes the head of a channel on the day of each run.
CI needs the pinned revision to hold a devenv that satisfies `require_version` of `devenv.yaml`, and this moves the revision:

```sh
devenv update nixpkgs
```

Add delivery jobs (image build, package publish) only for artifacts whose delivery the user named, as separate jobs that depend on `test`.
A job that publishes needs more than a read-only token, so give it a `permissions` block of its own.
That block replaces the one at the top, and every permission that it leaves out is `none`.
List everything that the job needs: `contents: read` to check out the repository, and for example `packages: write` to publish a package or an image to GitHub Packages.

`.github/workflows/pull-request.yml` checks the title and the body of every pull request, which become the subject and the message of the commit it lands as.
`check-pull-request` comes from the baseline and is on the PATH of the devenv shell:

```yaml
name: Pull request

permissions:
  contents: read

# A file of its own and not a job in ci.yml: an `edited` run that skipped the
# test job there would report that job as passed.
on:
  pull_request:
    types: [opened, edited, synchronize, reopened]

jobs:
  pull-request:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5
      - uses: cachix/install-nix-action@v31
      - uses: cachix/cachix-action@v17
        with:
          name: devenv
      - name: Install the devenv that devenv.lock pins
        run: |
          nix profile add --impure --expr '
            let
              lock = builtins.fromJSON (builtins.readFile ./devenv.lock);
              nixpkgs = builtins.fetchTree lock.nodes.nixpkgs.locked;
            in
            (import nixpkgs { }).devenv
          '
      # Anyone can write the title and the body, so they reach the command
      # through the environment and are never interpolated into the script.
      - name: Check the title and the body
        env:
          PR_TITLE: ${{ github.event.pull_request.title }}
          PR_BODY: ${{ github.event.pull_request.body }}
        run: devenv shell -- check-pull-request
```

Write it as it is, with its two comments: they say why the file is not folded into `ci.yml` and why the title and the body never appear in the `run:` line.

## Packages

Every package named in the interview is created with the `add-package` skill of this plugin, one invocation per package, core libraries first.
It decides the directory from the kind, creates the manifest with the stack's own initializer, writes `devenv.nix`, `README.md` and, for a package the interview gave an intent of its own, `INTENT.md` and its agent file, and registers the package in its workspace and the root `devenv.yaml`.
For a Python package whose tests the full check runs, it also writes the first test and the docstring of `__init__.py`.
The root workspace files are written before the first package of each language; their templates are in `add-package`'s `workspaces.md` reference.

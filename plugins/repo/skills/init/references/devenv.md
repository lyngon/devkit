# devenv

Assumes devenv 2.4 or later.
The root `devenv.nix` holds the languages, cross-cutting tools and hooks; each package holds its own `devenv.nix` with its tasks, hooks and processes; the root `devenv.yaml` imports the packages.

## Root files

### devenv.yaml

```yaml
# yaml-language-server: $schema=https://devenv.sh/devenv.schema.json
require_version: ">=2.4.0"

inputs:
  nixpkgs:
    url: github:cachix/devenv-nixpkgs/rolling
  git-hooks:
    url: github:cachix/git-hooks.nix
    inputs:
      nixpkgs:
        follows: nixpkgs
  lyngon:
    url: github:lyngon/devkit
    flake: false

imports:
  - lyngon/devenv
  - ./apps/{name}
  - ./libs/{name}
```

The `lyngon` input is the shared baseline module from the Lyngon devkit; `devenv update lyngon` bumps it.
The `git-hooks` input must be declared here because a remote import cannot add inputs.

`require_version` checks only the devenv CLI.
From 2.4 on, `devenv shell` and direnv no longer run the hook suite before every command, but only once `devenv.lock` pins the 2.4 modules; with an older lock, devenv warns that the CLI is newer than its input and still runs the hooks.
In adopt mode, update that input:

```sh
devenv update devenv
```

The CI workflows in [repo-files.md](repo-files.md) install the devenv of the nixpkgs revision that the lock pins.
When that devenv does not satisfy `require_version`, update the `nixpkgs` input too, which moves every tool of the shell:

```sh
devenv update nixpkgs
```

Add `nixpkgs.allow_unfree: true` only when a package needs an unfree tool, and say which in a comment.
Add the `secretspec` section when the repository needs secrets (see below).

### devenv.nix

```nix
{
  pkgs,
  lib,
  config,
  ...
}:
{
  # Baseline git hooks and the Nix and shell languages come from the lyngon
  # input. Override a baseline hook only with a comment saying why, e.g.
  # `git-hooks.hooks.typos.enable = false;`.
  lyngon.enable = true;
  # The repository follows the Lyngon structure; enables the validate-structure hook.
  lyngon.structure.enable = true; # {only when the repository adopts the structure}

  # Languages are enabled once, here, for the workspace at the root.
  languages.python = {
    enable = true;
    venv.enable = true;
    uv.enable = true;
    uv.sync.enable = true;
    uv.sync.allPackages = true;
  };

  # Stock hooks run on the whole repository; packages add only {name}- hooks.
  git-hooks.hooks = {
    ruff-format.enable = true;
    ruff.enable = true;
    # ruff.toml names the rule CPY001, and typos reads its prefix as a misspelling.
    typos.settings.ignored-words = [ "CPY" ];
  };

  packages = [ pkgs.jq ];

  enterTest = ''
    {repository-wide test command, or nothing}
  '';
}
```

The baseline's hooks are: nixfmt, shellcheck, markdownlint (one sentence per line, no length limit), prose-lint, ripsecrets, typos, end-of-file-fixer, trim-trailing-whitespace, check-merge-conflicts, actionlint, yamllint (relaxed), validate-documents (where the steering documents live, and what shape they and the files of the mistake ledger have), suppression-reasons (the reason in a second comment after each `# noqa`, `# ruff: noqa` and `# pyright: ignore` of a Python file or a stub, and that Python can read the file or the stub as source), and validate-structure (the dependency rules, member lists and package file set from `STRUCTURE.md`).
No hook checks a commit message: a pull request lands as one commit with its title and its body as the message, and the baseline's command `check-pull-request` checks those two, in the devenv shell and in the pull request workflow.
The options `lyngon.pullRequest.body.targetLines` and `lyngon.pullRequest.body.headroomLines` set how long a body may be, 40 and 20 content lines by default.
The option `lyngon.mistakes.maxAgeDays` sets how long a file of the mistake ledger, `docs/mistakes/`, is kept, 365 days by default.
The option `lyngon.scriptTools` lists the tools that the scripts and hooks of the plugins run, and the baseline adds them to the shell.
By default they are Python, Pygments, shfmt, git, the GNU core utilities, grep, findutils and sed.
A script written in bash also takes bash itself from the PATH, through its first line.
A value set there replaces the default, so build it from the default, as in `options.lyngon.scriptTools.default ++ [ pkgs.jq ]`.
The commands that a script runs for the repository, such as the `tofu` of a live mutation, come from the repository's shell.
The baseline sets `env.dontAddPythonPath`, so no Python package of the shell puts its modules on `PYTHONPATH`, neither one that `packages` or `lyngon.scriptTools` lists nor the tool of a git hook.
In a shell without `languages.python`, `python3` imports no module of such a package, and the package's programs still run.
A script there that imports a module gets its interpreter from `pkgs.python3.withPackages`.
The shell exports the variable, so in a `nix-shell -p` started from the shell no Python package puts its modules on `PYTHONPATH` either.
An interpreter from `python3.withPackages` imports its modules in that `nix-shell` too.
The option `lyngon.mcp.enable` writes `.mcp.json` with the devenv MCP server; it is off by default, because each Claude Code session then starts a server of its own.
The option `lyngon.fullCheck.showOutput`, on by default, makes a passing [full check](#verification) print the result of each git hook, the output of each task that runs before `devenv:enterTest`, and the output of `enterTest`, also in an agent session.
Otherwise devenv hides what passes.
A task keeps its output hidden with `showOutput = false;`.

Write `lyngon.structure.enable = true;` on a line of its own, exactly so: that line is the marker the `repo` plugin's session hook and `add-package` look for.

Do not enable `claude.code.enable`.
It would take over `.claude/settings.json` with a fixed key set and drop the marketplace registration.
Do not enable Claude Code hooks through devenv; the git hooks are the feedback loop, and the Claude Code hooks a Lyngon repository has come from the plugins.

### .envrc

```bash
#!/usr/bin/env bash

eval "$(devenv direnvrc)"

use devenv
```

`.envrc` serves direnv users and the `mkhl.direnv` VS Code extension.
Users without direnv get activation from `devenv hook <shell>` in their own shell configuration plus `devenv allow` in the repository; the repository cannot configure that for them, so the README says how.

## Package files

The `devenv.nix` of a package (`apps/{name}/devenv.nix`, `libs/{name}/devenv.nix`), of an infra module or of an environment (`infra/environments/{name}/devenv.nix`) holds its tasks, its own hooks and its processes.
It never enables a language; the workspace at the root owns the language, the lockfile and the environment.
Nor does it enable a stock hook (`ruff`, `terraform-format`); those are enabled once in the root `devenv.nix` and run on the whole repository.
Hooks are repository-wide in devenv and a hook's `files` holds one pattern, so two packages scoping the same hook fail evaluation with conflicting definition values.
A package adds only the custom `{name}-` hooks of its stack below, scoped to the package with `files`.

The `add-package` skill writes this file from its `package-files.md` reference; its `workspaces.md` reference has the root workspace file per language.

A package's tests run in a task of its `devenv.nix`, `{name}:test`, with `after = [ "devenv:enterShell" ];`, `before = [ "devenv:enterTest" ];` and `wantedBy = [ "devenv:enterTest" ];`, as `add-package` writes it.
`devenv test` runs only the tasks that `devenv:enterTest` depends on, so `before` is what makes a failing package test fail the full check, locally and in CI.
`after` starts the task once the shell is set up; with `before` alone a Python test starts with the first tasks of the run, before the uv sync has installed pytest.
`wantedBy` keeps the task out of shell entry: without it, a task ordered after `devenv:enterShell` runs each time the shell starts.
A test too slow for the full check stays out of it, and the package's `README.md` lists its command instead.

## Stacks

`languages.*` and the stock formatter and linter hooks go in the root `devenv.nix`, once per language; the custom `{name}-` hooks go in each package's `devenv.nix`.
Formatters are always enabled.
Linters are enabled when they need no project configuration.
Linters whose configuration `init` writes (ruff, eslint) are enabled with it.
Linters that need configuration `init` does not write (clippy) are written as commented-out lines with a one-line reason, for the owner to enable.
Hook names are exact `git-hooks.hooks.<name>` names from git-hooks.nix.

| Stack | `languages.*` | Formatter hooks | Linter hooks | Commented out | `.gitignore` |
| --- | --- | --- | --- | --- | --- |
| Python (uv) | `python = { enable = true; venv.enable = true; uv.enable = true; uv.sync.enable = true; uv.sync.allPackages = true; }` | `ruff-format` | `ruff`, `{name}-basedpyright` (custom, below) | | `__pycache__/`, `*.py[cod]`, `.venv/`, `.pytest_cache/`, `.mypy_cache/`, `.ruff_cache/`, `dist/`, `*.egg-info/` |
| TypeScript (pnpm) | `javascript = { enable = true; pnpm.enable = true; pnpm.install.enable = true; }; typescript.enable = true;` | `prettier` | `{name}-tsc`, `{name}-eslint` (custom, below) | | `node_modules/`, `dist/`, `.pnpm-store/`, `*.tsbuildinfo`, `coverage/` |
| Rust | `rust.enable = true;` (channel `nixpkgs`; use `channel = "stable"` with the `rust-overlay` input only when a newer toolchain is required) | `rustfmt` | | `clippy` (compiles the crate on every commit) | `target/` |
| Go | `go.enable = true;` | `gofmt` | `golangci-lint` | | `/bin/`, `*.test`, `coverage.out` |
| Nix | `nix.enable = true;` | `nixfmt` (baseline) | `deadnix`, `statix` | | |
| Shell | `shell.enable = true;` | `shfmt` | `shellcheck` (baseline) | | |
| OpenTofu | `opentofu.enable = true;` | `terraform-format` (runs `tofu fmt`) | `{name}-tflint` (custom, below) | | `.terraform/`, `*.tfstate`, `*.tfstate.*`, `crash.log`, `*.tfvars` (may hold secrets; `.terraform.lock.hcl` is committed) |
| Haskell | `haskell.enable = true;` (`stack.enable` and `cabal.enable` default to true; disable the one not used) | `ormolu`, `cabal-fmt` | `hlint` | | `dist-newstyle/`, `.stack-work/`, `*.hi`, `*.o` |

A stack outside this table gets `languages.<name>.enable = true` when devenv has it, no hooks beyond the baseline, and a note in `README.md` that hooks for it are not configured.

### Python: ruff.toml

Written at the repository root when Python is in the stack.
It selects every stable rule; each ignore carries its reason.
`target-version` comes from `requires-python` in the root `pyproject.toml`.
The file ignores the rule `CPY001`, and the baseline's typos hook reads the prefix `CPY` as a misspelling.
So the root `devenv.nix` of a repository with this file gives typos that word, as the [template above](#devenvnix) does.

```toml
[lint]
select = ["ALL"]
ignore = [
  "COM812",  # conflicts with the formatter
  "CPY001",  # files carry no copyright notice; a LICENSE at the root, when there is one, covers them
  "D105",    # magic methods document themselves
  "D107",    # the class docstring covers __init__
  "D203",    # D211 is kept: no blank line before a class docstring
  "D213",    # D212 is kept: the summary starts on the first line
  "EM101",   # a plain message literal in raise is readable
  "FIX002",  # TODOs are allowed; TD checks their form
  "SIM108",  # a ternary is not always clearer than if/else
  "TC001",   # annotation imports stay at runtime: pydantic and FastAPI evaluate them
  "TC002",
  "TC003",
  "TD002",   # no author on a TODO; git blame has it
  "TD003",   # no issue link required on a TODO
]

[lint.per-file-ignores]
"**/tests/**" = [
  "D1",      # test names state the behaviour
  "INP001",  # pytest collects tests/ without __init__.py
  "PLR2004", # expected values are literals
  "S101",    # pytest asserts
]

[lint.flake8-import-conventions]
banned-from = ["collections.abc", "datetime", "typing"]

[lint.flake8-import-conventions.extend-aliases]
"collections.abc" = "ct"
"datetime" = "dt"
"typing" = "t"

[lint.flake8-tidy-imports]
ban-relative-imports = "all"
```

It is the only ruff configuration in the repository.
Ruff uses the nearest configuration and does not merge, so a `[tool.ruff]` table in a package's `pyproject.toml` would silently replace this file for that package.
In adopt mode, move an existing ruff configuration here and show the diff; carry over an ignore only with its reason.
Existing code that fails the new rules is fixed, or the owner accepts a temporary ignore with a reason; never lower the selection to make code pass.

### Python: basedpyright

The type checker, in its strictest mode, configured in the root `pyproject.toml`:

```toml
[tool.basedpyright]
typeCheckingMode = "all"
```

Every rule is an error; disable one only with a comment giving the reason.
No `venvPath` or `venv`: basedpyright resolves installed packages through the active interpreter, which is the uv environment because `languages.python` sets `venv.enable`.
Without it devenv syncs the environment but leaves the Nix interpreter active.
`uv.sync.allPackages` installs every workspace member into the environment; without it `uv sync` installs only the root project, which depends on no member, and a test that imports its own package fails the hook.
Set the option also in a repository that holds one project at its root and no workspace member, because `uv sync` installs the same packages there with it and without it, and the option is then already set when the repository gets its first member.
A package's `pyproject.toml` has no `[tool.basedpyright]` table.

It comes from nixpkgs, in the root `devenv.nix`: `packages = [ pkgs.basedpyright ];`.
Not from PyPI: the wheel bundles a prebuilt Node binary that runs on NixOS only with nix-ld.

The package's `devenv.nix` runs it on the package:

```nix
git-hooks.hooks."{name}-basedpyright" = {
  enable = true;
  name = "{name} basedpyright";
  entry = "basedpyright libs/{name}";
  files = "^libs/{name}/.*\\.pyi?$";
  pass_filenames = false;
};
```

In adopt mode, fix what is cheap, then record the rest with `basedpyright --writebaseline` and commit `.basedpyright/baseline.json`.
Only errors outside the baseline fail the hook, and basedpyright drops entries from it as they are fixed; nothing is ever added to it by hand.

### Python: the first test

A Python project whose tests the full check runs gets one test when it holds none.
Such a project is the project at the root when `enterTest` runs pytest, and each package whose `devenv.nix` holds a `{name}:test` task.
pytest exits with status 5 when it collects no test, and the full check then fails.
The test is `tests/test_{import_name}.py`, next to the `src/` of the project, where `{import_name}` is the name of the package directory under `src/`:

```python
import {import_name}


def test_the_package_imports() -> None:
    assert {import_name}.__name__ == "{import_name}"
```

Write no such test into a project that already holds a test, as when the owner brings the tests or adopt mode finds them.

The `__init__.py` of that package opens with a one-line docstring that says what the package is for, also when the stack's initializer wrote the file.
Without a docstring, ruff reports `D104` for the package.
The docstring line stays within the line length that ruff checks, which is 88 characters unless `ruff.toml` sets another.
For a longer line, ruff reports `E501`.
An `__init__.py` that the skill writes holds the docstring and nothing else.
In the `__init__.py` that `uv init --lib` wrote, the docstring replaces the function `hello`, for which ruff reports `D103`.

### TypeScript: tsconfig.base.json and eslint.config.js

Written at the repository root when TypeScript is in the stack.
The compiler and the linter are separate checks: `tsc` enforces the flags, typescript-eslint adds the rules that need type information and that `tsc` does not check (floating promises, `any` leaking through untyped values, exhaustive `switch`).

The lint and compiler dependencies go in the root `package.json`, which is private and holds no code:

```json
{
  "name": "{repository}",
  "private": true,
  "type": "module",
  "devDependencies": {
    "@eslint/js": "^10.0.1",
    "eslint": "^10.11.0",
    "eslint-plugin-import-x": "^4.17.1",
    "typescript": "~6.0.3",
    "typescript-eslint": "^8.70.1"
  }
}
```

Add them with `pnpm add -w -D`, then set `typescript` to `~6.0.3` by hand if pnpm chose a newer major.
typescript-eslint 8 supports TypeScript below 6.1; TypeScript 7 (the native compiler) has no JavaScript API for it yet.
Lift the pin when typescript-eslint's `typescript` peer range includes 7.

`unrs-resolver`, a dependency of `eslint-plugin-import-x`, has an install script that only builds a fallback for platforms without a prebuilt binary.
pnpm 11 refuses unreviewed install scripts, so deny it in `pnpm-workspace.yaml`:

```yaml
allowBuilds:
  unrs-resolver: false
```

`tsconfig.base.json`:

```json
{
  "compilerOptions": {
    "target": "es2024",
    "lib": ["es2024"],
    "module": "nodenext",
    "moduleResolution": "nodenext",
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noImplicitReturns": true,
    "noFallthroughCasesInSwitch": true,
    "noPropertyAccessFromIndexSignature": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "allowUnreachableCode": false,
    "allowUnusedLabels": false,
    "verbatimModuleSyntax": true,
    "erasableSyntaxOnly": true,
    "isolatedModules": true,
    "forceConsistentCasingInFileNames": true,
    "skipLibCheck": true
  }
}
```

`lib` holds only the language; a package adds `"dom"` or `"types": ["node"]` (with `@types/node` as its dev dependency) for its runtime.

`eslint.config.js`:

```js
import js from "@eslint/js";
import { importX } from "eslint-plugin-import-x";
import { defineConfig } from "eslint/config";
import * as module from "node:module";
import tseslint from "typescript-eslint";

export default defineConfig(
  { ignores: ["**/dist/", "**/generated/"] },
  js.configs.recommended,
  tseslint.configs.strictTypeChecked,
  tseslint.configs.stylisticTypeChecked,
  {
    languageOptions: {
      parserOptions: {
        projectService: true,
        tsconfigRootDir: import.meta.dirname,
      },
    },
    plugins: { "import-x": importX },
    rules: {
      // Not in the presets.
      "@typescript-eslint/strict-boolean-expressions": [
        "error",
        { allowNumber: false, allowString: false },
      ],
      "@typescript-eslint/switch-exhaustiveness-check": [
        "error",
        {
          considerDefaultExhaustiveForUnions: true,
          requireDefaultForNonUnion: true,
        },
      ],
      // Named exports only.
      "import-x/no-default-export": "error",
      // Node builtins: the node: prefix, imported as a namespace.
      "no-restricted-imports": [
        "error",
        {
          paths: module.builtinModules
            .filter((name) => !name.startsWith("node:"))
            .map((name) => ({ name, message: `Import "node:${name}".` })),
        },
      ],
      "no-restricted-syntax": [
        "error",
        {
          selector:
            "ImportDeclaration[source.value=/^node:/] > :matches(ImportSpecifier, ImportDefaultSpecifier)",
          message:
            'Import a Node builtin as a namespace: import * as fs from "node:fs".',
        },
      ],
    },
  },
  {
    // Configuration files are plain JavaScript outside every tsconfig.
    files: ["**/*.js", "**/*.mjs", "**/*.cjs"],
    extends: [tseslint.configs.disableTypeChecked],
  },
  {
    // Tools read their configuration through the default export.
    files: ["**/*.config.{js,mjs,cjs,ts,mts,cts}"],
    rules: { "import-x/no-default-export": "off" },
  },
);
```

It is plain JavaScript because ESLint reads it directly, and it is the only ESLint configuration in the repository.

A package's `tsconfig.json` extends the base and sets only what its runtime needs:

```json
{
  "extends": "../../tsconfig.base.json",
  "compilerOptions": { "noEmit": true, "types": ["node"] },
  "include": ["src", "tests"]
}
```

The package's `devenv.nix` runs both checks.
They are custom hooks because the `eslint` hook in git-hooks.nix runs the nixpkgs ESLint, which cannot load the workspace's typescript-eslint:

```nix
git-hooks.hooks = {
  "{name}-tsc" = {
    enable = true;
    name = "{name} tsc";
    entry = "pnpm exec tsc -p libs/{name}";
    files = "^libs/{name}/.*\\.(ts|tsx|mts|cts)$";
    pass_filenames = false;
  };
  "{name}-eslint" = {
    enable = true;
    name = "{name} eslint";
    entry = "pnpm exec eslint --max-warnings 0 --no-warn-ignored";
    files = "^libs/{name}/.*\\.(ts|tsx|mts|cts|js|jsx|mjs|cjs)$";
  };
};
```

In adopt mode, move an existing ESLint configuration and compiler flags into these files and show the diff.
Existing code that fails is fixed, or the owner accepts a scoped `rules` override with a reason; never drop a preset to make code pass.

### OpenTofu: tflint

tflint and the ruleset of the cloud in use come from nixpkgs, in the root `devenv.nix`, so nothing is downloaded at lint time:

```nix
packages = [ (pkgs.tflint.withPlugins (p: [ p.tflint-ruleset-aws ])) ];
```

nixpkgs also has `tflint-ruleset-google`.
The rulesets are enabled in `.tflint.hcl` at the repository root:

```hcl
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
}
```

The `aws` block has no `source` or `version`, because nixpkgs decides the version; a `version` that differs from it fails with "Plugin not found".

Each root and each HCL module runs it on its own directory, from its `devenv.nix`:

```nix
{ config, ... }:
{
  git-hooks.hooks."{name}-tflint" = {
    enable = true;
    name = "{name} tflint";
    entry = "tflint --chdir=infra/environments/{name} --config=${config.devenv.root}/.tflint.hcl";
    files = "^infra/environments/{name}/.*\\.tf$";
    pass_filenames = false;
  };
}
```

The stock `tflint` hook in git-hooks.nix passes file names, which tflint has rejected since 0.47; it stays disabled.
`--config` is absolute because tflint resolves it against the `--chdir` directory.
Without `--config`, tflint looks for `.tflint.hcl` only in that directory and silently runs without the AWS ruleset; `--recursive` has the same trap, since it reads the `.tflint.hcl` of each directory it visits.
A root is linted without the modules it calls, so every module gets its own hook.

## Secrets

Always `secretspec`.
When the interview names secrets:

`devenv.yaml`:

```yaml
secretspec:
  enable: true
  profile: development
  provider: keyring
```

`secretspec.toml`:

```toml
[project]
name = "{repository name}"
revision = "1.0"

[profiles.default]
{SECRET_NAME} = { description = "{what it is for}", required = true }

[profiles.development]
{SECRET_NAME} = { description = "{what it is for}", required = false }
```

Providers: `keyring` for developers, `env` for CI, `dotenv` only when the user asks; `onepassword` and `lastpass` exist too.
Never write a secret value anywhere in the repository.

## Services

Only for services the user confirmed by name in the interview:

```nix
services.postgres = {
  enable = true;
  initialDatabases = [ { name = "{name}"; } ];
};
```

Never add a service because the stack suggests one.

## Activation and editors

- **direnv**: `direnv allow` once; `.envrc` does the rest.
- **devenv hook**: `eval "$(devenv hook zsh)"` (or `bash`, `fish`; `devenv hook fish | source`) in the user's shell configuration, then `devenv allow` in the repository. Subshell-based, deactivates on leaving the directory.
- **VS Code**: open the repository with `code .` from a shell where the devenv environment is loaded. A window starts with the environment of the `code` command that opened it, and the Claude Code extension reads the PATH of every session in the window once, from that environment, so the tools of the plugins' hooks come from there. The `mkhl.direnv` extension brings later changes of `.envrc` into the editor and its terminals, but not into that PATH. The `repo` plugin's hooks export the current environment into each agent's Bash commands and refresh it when the devenv files change, and say at session start when the hooks' PATH lacks `python3`, `shfmt`, `pygmentize`, `git`, `cat`, `grep`, `find` or `sed`.
- **AI agents**: devenv detects Claude Code and switches to quiet, non-TUI output on its own. Set `DEVENV_NO_AI_AGENT=1` to disable that.

## Verification

```sh
devenv test
```

runs `prek run --all-files` for every hook and the test task of every package, then `enterTest`.
When a hook fails on generated or vendored files, exclude the path with `excludes` on that hook rather than disabling the hook.
A list set on `markdownlint.excludes` replaces the baseline's, so repeat its entry `"(^|/)\\.claude/CLAUDE\\.md$"` there: an agent file, at the root or in a package, holds import lines and no heading.

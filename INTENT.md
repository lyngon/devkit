# Intent

What this repository is for, for whom, and what done means.
It changes when the purpose changes, not when the plan changes.

## Product

**Lyngon devkit** is the shared foundation for software development at Lyngon: the reusable pieces a repository needs to work the Lyngon way.
Today that is a Claude Code plugin marketplace (in-house skills, vendored third-party skills, pinned third-party plugins), the shared devenv module every repository imports, and the shared documents behind both.
Other organizations and developers who adopt the Lyngon way, such as Lyngon's clients, can use it too, without anything only Lyngon holds.
Its measure is the projects built with it, so a mechanism of the devkit is judged by what it does for those projects and by what it costs each of them.

## For whom

- Repository: Lyngon staff who write, vet or maintain the shared pieces.
- Artifacts: Lyngon staff and their coding agents, in every Lyngon repository.
- Adopters, second: other organizations and developers and their coding agents, in their own repositories.

## Done means

- A new repository set up with `/repo:init` looks and behaves like every other Lyngon repository.
- Every skill and every baseline tool used at Lyngon is installed from here, never copy-pasted.
- Every third-party piece listed here was read by a named person at a recorded commit.
- A project built with the devkit does what its `INTENT.md` says, stays cheap to change when that intent changes, and reaches review without hand work that a tool could do.

## Failure means

- Skills or devenv configuration drift between repositories because copying was easier than importing.
- A vendored skill or pinned plugin lands in a project without a provenance record.
- The devkit becomes a second place to maintain what a repository's own files already say.
- An adopter needs a key, an account or a repository that only Lyngon holds.

## Non-goals

- Distributing personal or machine-level preferences. Those live in each person's global `CLAUDE.md`.
- Supporting any agent harness other than Claude Code. A second harness would be a port.
- Supporting macOS or Windows. Lyngon machines run Linux, and an adopter accepts that as it accepts Nix and devenv.
- Supporting a development repository without Nix and devenv.
- Hosting application code or anything that is not reusable across repositories.

## Priorities

- Lyngon's repositories over adopters' repositories.
- What a project's `INTENT.md` says over a locally better idea.
- Code that the next person can change over code that lands sooner.
- A need that a run showed over a reversible risk that someone imagined.

## Horizon

Years. This is infrastructure for every Lyngon repository.

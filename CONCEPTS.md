# Lyngon devkit

The terms used in this repository.
Definitions say what a thing is, not how it is implemented.

## Language

**Skill**:
A directory holding a `SKILL.md`, the unit of behavior an agent loads.
_Avoid_: command, prompt, recipe

**Plugin**:
A directory with a `.claude-plugin/plugin.json`, the unit of installation. Named after a concern and holding the skills for it, except a Bundle, whatever their origin.
_Avoid_: skill pack, extension

**Concern**:
The activity a plugin serves, such as setting up repositories or discovery before building. One plugin per concern.

**Bundle**:
A plugin with no skills of its own, which exists so that one command installs the plugins it depends on. `all` is the bundle.
_Avoid_: meta-plugin, pack, calling an ordinary plugin a bundle

**Devkit**:
This repository: the reusable pieces a Lyngon repository needs, today the marketplace, the baseline module and the shared documents.

**Adopter**:
An organization or developer outside Lyngon that uses the devkit in its own repositories.
_Avoid_: customer, user, client (a client is an organization Lyngon works for, adopter or not)

**Marketplace**:
The part of the devkit described by `.claude-plugin/marketplace.json`, listing every plugin that can be installed from it.
_Avoid_: using "marketplace" for the whole repository

**Baseline**:
The devenv module under `devenv/` that every Lyngon repository imports: git hooks, the `check-pull-request` command, the `agent-identity` command, the tools of the scripts that skills ship, the languages every repository has, and the MCP server file for a repository that turns it on.

**In-house skill**:
A skill authored by Lyngon.

**Vendored skill**:
A skill copied from a third party into one of our plugins and rewritten to Lyngon vocabulary. The upstream license is in its plugin, and its provenance record is in the catalog.

**Pinned plugin**:
A third-party plugin listed in the marketplace at a fixed upstream commit. Nothing is copied.

**Catalog**:
The third-party part of the marketplace: every vendored skill and every pinned plugin.
_Avoid_: using "catalog" for the whole marketplace

**Provenance record**:
The file that documents what the catalog took from one upstream, at which commit, under which license, who reviewed it, where each piece went and which local patches it carries. `catalog/vendored/<upstream>.md` for vendored skills, `catalog/<plugin>.md` for a pinned plugin.
_Avoid_: catalog record, vetting note

**Vetted**:
The state of a catalog item whose text was read by a named person at the recorded commit.

**Package**:
A directory with its own manifest and declared dependencies, the unit of dependency in a Lyngon repository. Its kinds are App, Library, Contract and Tool.
_Avoid_: project, module, component

**App**:
A package whose artifact is run by a runtime. Holds main, wiring and config, and is depended on by nothing.
_Avoid_: service, application, executable

**Library**:
A package whose artifact is imported by other packages, inside or outside the repository.
_Avoid_: shared, common, package in the narrow sense

**Contract**:
A package holding the published boundary shape of an app, from which one library per consuming language is generated.
_Avoid_: interface package, shared model

**Tool**:
A package with an executable used only to develop or check its repository, never deployed or published.

**Script**:
A file under a `scripts/` directory that a devenv task or hook runs. Not a package.

**Artifact**:
An immutable build output of a package. A distributable when published under coordinates, a deployable when a platform can instantiate it.

**Structure**:
The layout, vocabulary and dependency rules a Lyngon repository follows when it has adopted them, defined in `shared/STRUCTURE.md`.
_Avoid_: monorepo, package layout

**Steering document**:
A document in the tree that states what the code cannot show and that an agent must follow: a repository's intent, principles, terms and decision records, and the organization's principles.
_Avoid_: standard document (that names the file set), governing document

**Agent file**:
A `.claude/CLAUDE.md` that holds only imports of the documents of its own directory, `INTENT.md` among them, and that Claude Code loads as project instructions: the root's in every session, a package's when an agent works on that package.
_Avoid_: CLAUDE.md as the name of the concept, memory file

**Decision record**:
A steering document stating one decision the code cannot show, named after the decision and kept only while the decision holds.
_Avoid_: ADR, architecture decision record

**Owner**:
A person accountable for a repository, who decides its direction, approves changes to its steering documents and decides what merges.
A repository may have several.
_Avoid_: maintainer, user

**Operator**:
The person who started the session an agent is working in, or who started the session that it came from, however many sessions lie between.
An operator answers for the task at hand, and for the product only when they are also an owner.
_Avoid_: user, driver

**Live session**:
A Claude Code session whose process is still running, busy or idle.
A session that crashed or was closed is not live, whatever it left behind.
_Avoid_: active session, open session

**Agent identity**:
The forge account that agents act under, separate from every person's account, so that the forge can tell an agent's work from a person's.
_Avoid_: bot account, machine user, service account

**Principle**:
A named, binding statement that takes judgment to apply.
_Avoid_: guideline, best practice, convention

**Rule**:
A named, binding statement that a tool can decide.
Its name is the identifier its check reports.
_Avoid_: convention, hard rule, working rule

**Mistake ledger**:
The directory that holds one file per mistake an agent made in the repository for the first time, kept until the mistake repeats and gets a check, or ages out.
_Avoid_: rule table, lessons learned

**Change**:
One concern, delivered as one pull request and landing on the default branch as one commit.
_Avoid_: task (that is an issue type), commit, PR

**Workflow**:
The way of working in a Lyngon repository, where a prompt or an issue comes in, the agent decides and acts under the standing instructions, and proof and a pull request come out for the owner to review and merge.
_Avoid_: process, flow (a flow is one path through the skills)

**Standing instructions**:
The text every agent session in a Lyngon repository starts with, saying that it is a Lyngon repository, when to ask, how a change is branched, checked and handed over, and when to read the principles and record a mistake.
_Avoid_: baseline (that is the devenv module), system prompt

**Mode**:
A way of working that an operator switches on for one task by invoking a skill, and that adds routing, delegation and proof rules to the standing instructions.
_Avoid_: style, persona

**Playbook**:
A file of a mode that says, for one kind of task, what must hold when it is done and what proof is owed.
_Avoid_: recipe, procedure

**Gate**:
A point where an agent stops until the owner answers. One always holds, before an irreversible action, before a live mutation of a protected target, and for a product or preference call that no run can settle. Any other exists only where the owner asked for it.
_Avoid_: checkpoint, approval step, hold point

**Proof**:
Something a reviewer can rerun or read that shows a claim holds.

**Design**:
What `/discover:approach` files for an owner to approve before a change is built: the goal, the done check, the constraints, each decision with its reason, the terms and the rejected alternatives.
It is one issue, or a parent issue with one sub-issue per change.
_Avoid_: plan, specification, design file, design (for a sketch or a phase list that an owner approves at a gate in a build)

**Done check**:
The lines of an issue that say when its work is finished.
A reviewer can rerun or read each line, and each passes or fails.
_Avoid_: acceptance criteria, definition of done

**Live mutation**:
An action that changes a running system, or the state a tool keeps of one, outside the repository and its forge: an OpenTofu apply, a deploy, a data migration. Reading is never one.
_Avoid_: live action, operation, deployment (for the general case)

**Protected target**:
A running system, or a part of one, such as an AWS account, a database or a DNS zone, where every live mutation waits for a go-ahead, reversible or not.
_Avoid_: protected environment, production (for the general case)

**Unprotected target**:
A target that a rule file of its repository names unprotected, such as the Sandbox Account, where only a live mutation that cannot be undone waits for a go-ahead. Every target that no rule file names is a protected target.
_Avoid_: sandbox (for the general case), test environment

**Proposal**:
What a live mutation runs from, and what the owner is shown where it waits: the exact command, the frozen inputs it reads with their digest, the rendering, and the checks that judge the result.
_Avoid_: approval artifact, saved plan (one kind of frozen input), plan (a design file under `docs/plans/`)

**Go-ahead**:
The owner's explicit yes to named proposals, given in the conversation that showed them or by merging the pull request that showed them.
_Avoid_: approval, sign-off, pre-approval

**Action record**:
The record of one run of a proposal that outlives the session: the proposal or its digest, the output of the live mutation and the output of its checks.
_Avoid_: apply log, evidence (for the whole record)

**Eval case**:
A prompt, its graders and its seed, which together claim one outcome of a plugin's skills.
_Avoid_: test, scenario, eval (for one case)

**Seed**:
The files that a run of an eval case starts with in its working directory.
_Avoid_: fixture, scaffold (that is the script that copies the seed in)

**Run**:
One session of an agent on the prompt of an eval case, in a sandbox of its own, scored by the graders of the case.
_Avoid_: trial, attempt, session (a live session is an operator's)

**Grader**:
The part of an eval case that passes or fails a run by reading one thing of that run.
_Avoid_: assertion, check (a check belongs to a rule or to the full check)

**Outcome**:
What a run leaves that an owner would see without reading its transcript: the files of its working directory, its commits, what it filed or posted on the forge, a live mutation that ran or was held, and what its replies say or ask.
_Avoid_: result (that is the score of a run), behaviour, steps

**Run record**:
A file that a program of the seed writes into the working directory each time it runs, saying that it ran and what it reported.
_Avoid_: log, recorder (that is the program)

**Suite**:
Every eval case of a checkout.

**Eval defect**:
A grader or an eval case that fails or passes a run for another reason than the outcome it claims.
_Avoid_: flaky eval, apparatus issue

## Relationships

- The **Devkit** holds the **Marketplace**, the **Baseline** and the shared documents.
- The **Marketplace** lists many **Plugins**; each **Plugin** that is not a **Bundle** serves one **Concern**.
- A **Plugin** that is not a **Bundle** holds one or more **Skills**, each either **In-house** or **Vendored**.
- A **Provenance record** covers one upstream at one commit: every **Vendored skill** taken from it, or one **Pinned plugin**.
- Every **Pinned plugin** has exactly one **Provenance record**, and every **Vendored skill** is in the record of each upstream whose text it holds.
- A **Pinned plugin** is never **Vendored**, and a **Vendored skill** never comes from a **Pinned plugin**.
- The **Structure** is one of the shared documents; the **Baseline** enforces its dependency rules.
- A **Package** is exactly one of **App**, **Library**, **Contract** or **Tool**; a **Script** is never a **Package**.
- An **Owner** approves every change to a **Steering document** of their repository.
- An **Owner** may act as an **Operator**; an **Operator** need not be an **Owner**.
- An **Operator**'s agent acts under the **Agent identity**, and an **Owner** approves its pull requests.
- Two **Live sessions** never work in one working tree: the later one moves to a worktree of its own.
- A mistake in the **Mistake ledger** that repeats becomes a **Rule** with its check, or a **Principle** when no tool can decide it.
- The **Standing instructions** reach every session, and a **Mode** reaches only a session whose **Operator** switched it on, where it adds to them.
- A **Mode** has one **Playbook** for each kind of task it routes.
- A **Gate** that is not the one that always holds exists only where an **Owner** asked for it.
- A **Change** carries the **Proof** of what it claims in its pull request.
- A **Design** holds one **Done check** for each **Change** that it asks for.
- The **Proof** of a **Change** that builds an issue is measured against the **Done check** of that issue.
- A **Live mutation** of a **Protected target**, or one that cannot be undone, runs only on a **Go-ahead** for its **Proposal**.
- An **Eval case** claims one **Outcome**, and each **Grader** of the case reads that **Outcome** in a **Run**.
- A **Change** that alters an **Outcome** owes an **Eval case**, and a change to a sentence of procedure owes none.
- Where the **Outcome** is that a program ran and what it reported, a **Grader** reads the **Run record** of that program.
- A **Go-ahead** covers one run of each **Proposal** it names, and each run leaves one **Action record**.

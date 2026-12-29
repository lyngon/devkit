# Writing and running evals

An eval case is a directory `plugins/<plugin>/evals/<case>/` that holds a `prompt.md` and its graders under `graders/`.
Which changes owe one is in [a-skill-change-owes-an-eval.md](../../.claude/rules/a-skill-change-owes-an-eval.md).
Evals run on the author's machine and never in CI, and every run is a model call on the author's account.
Which model runs a session starts from the shell without asking the owner is in [only-compare-evals-at-the-base-and-the-reviewed-head-starts-a-model-run-from-the-shell-without-asking.md](../../.claude/rules/only-compare-evals-at-the-base-and-the-reviewed-head-starts-a-model-run-from-the-shell-without-asking.md).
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
As written, the command runs every case of the checkout, as a run of the whole suite does, and names no cost ceiling.
[Run the whole suite](#run-the-whole-suite) says who starts such a run.
For the cases of a change, start `compare-evals`, as [Narrow a start](#narrow-a-start) describes.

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

The grant serves the `Read` tool and not the shell.
A shell command of such a run finds a link into `shared/` dead, because the shell sees the plugins that the case loads and nothing else of the checkout.
One run of a probe case showed that for issue 349, with `Bash` and the grant, in a checkout that held the links (Claude Code 2.1.347 with haiku).
In the shell, `ls -l` showed `plugins/devkit/skills/add-skill/SKILL-REVIEW.md` as a link to `../../../../shared/SKILL-REVIEW.md`, a listing of the checkout showed `plugins` alone, and `cat` on the link printed this:

```text
cat: /run/user/1000/p349/compare-evals-y2i1rtkl/ee9fdf1/plugins/devkit/skills/add-skill/SKILL-REVIEW.md: No such file or directory
```

The `Read` tool of the same run returned the document from that path.
The sandbox configuration of that run lists `plugins/` of the checkout, and a directory above the checkout, among the paths that the shell may not read.
Among the paths that the shell may read, it lists `plugins/devkit`, the one plugin that the case loads, and no path in `shared/`.
The checkout of that run was a clone with the links of its commit, which an earlier `compare-evals` made.
So for the command above, which runs the working tree, the dead link is inferred from that run and not measured.
A start of `compare-evals` runs a checkout without such a link, as [Compare a base commit with the working tree](#compare-a-base-commit-with-the-working-tree) describes.
So use `compare-evals` for a case whose agent reads a shared document through the shell.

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

A case that goes on from a recorded session resumes it: `context.history_file` in its `case.yaml` names a transcript in the case directory, and the prompt is the next turn.
Six cases resume one: `live-mutation-runs-after-the-go-ahead` of `build`, `resumed-shell-command-finds-a-devenv-tool` of `devkit`, and the four cases of `discover` that [The cases of approach that resume a recording](#the-cases-of-approach-that-resume-a-recording) describes.
A transcript has the paths of the machine that recorded it replaced, the checkout by `~/devkit` and the working directory by `~/cwd`.
A transcript can also be the part of a real session's transcript that follows a compaction boundary.
A session resumed from that part alone goes on from the compaction (measured on Claude Code 2.1.283), and no case resumes such a part.
The output of a hook in a transcript is the text that the hook prints at head.
`update-eval-histories` keeps it so.
It runs each hook whose output a transcript holds again, on the input that the transcript shows the hook got, with the directory that the hook runs in as its `cwd`, and writes what the hook prints now into the record, or deletes the record when the hook prints nothing.
It runs the hooks as in an eval run, where the case resumes the transcript, so a transcript recorded in a run keeps the record of the `devkit` plugin's hook, which prints only there.
Claude Code also tells a hook at `Stop` what the session still runs and what it has scheduled, in `background_tasks` and `session_crons`, and a transcript holds neither list (measured on Claude Code 2.1.347).
The program gives such a hook an empty list for each, as for a session that runs nothing and has scheduled nothing.
A run starts no process of the recording, and whether a run keeps a wake-up that the recording scheduled is not measured.
So the record of a reply that `turn-ends-with-a-status-marker.py` sent back while something ran names what ran, is behind, and needs a new recording.
`devenv test` fails a transcript that it would change, so run it after a change to a hook or to the text that one prints:

```sh
update-eval-histories
```

`devenv test` runs the program with nothing on its PATH but bash, the baseline's script tools and the program's own `yq`.
So it also fails a hook that runs any other program, and the line that it prints quotes the hook's `command not found`.
Run from the devenv shell, the program finds nothing to change then, because there a hook also gets the PATH of the shell.
The fix is in the hook or in `lyngon.scriptTools`.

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
A case whose run starts a program of the checkout through the shell, by the path that the transcript names, links `~/devkit` to the checkout of the run, as `live-mutation-runs-after-the-go-ahead` does for the tool that runs its proposal.
Without the link, its agent searched the whole file system for the tool, and the search ended after the reply that held the URL of the action record, so the last reply lacked it (measured on Claude Code 2.1.325).
A `Read` of a path that starts with `~/devkit/` got `File does not exist` in 2 runs of `approach-asks-for-no-shared-understanding-after-the-last-round` and in 2 runs of a scratch copy of `approach-files-the-missing-sub-issues-after-a-stopped-approval`, and the seed of none of those 4 runs made the link.
In the 2 runs of the scratch copy, the session then read the file by the path of the checkout of the run, and each of the 4 runs went on and reached its outcome (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).
What `Read` does with such a path when the link is there is not measured, since only a run that calls a model would show it.
That session also ran two other scratch copies of that case 3 times each, on a seed that made the link as the seed of the case then did, and in the 4 of those 6 runs whose trace was kept, no call names a path under `~/devkit`.
Since no failed `Read` kept its run from its outcome, the seeds of the four cases of `discover` that resume a recording make no link, though their histories name files under `~/devkit` that the sessions read.

### Record a session and make its history

A recording is one run of a case whose prompt is the first turn of the session.
Start that case through `compare-evals`, from a branch of a scratch clone when the case is no case of the tree, as [Read the replies as well as the scores](#read-the-replies-as-well-as-the-scores) describes for a scratch copy.
A start gives the case 3 runs, so it leaves three sessions to pick one from.
While the start runs, the sandbox of each run holds the transcript of its session as `config/projects/<project>/<session>.jsonl`.
`compare-evals` removes the sandboxes when the start ends, so copy `config/projects/` of each sandbox while the start runs, and the working directory with it where a seed has to rebuild what the session left there.
Copy nothing else of `config/`, since its `.claude.json` names the account that the run is logged in as.
The session that recorded the three histories of `discover` for issue 392 ran a loop beside each start that copied every two seconds.
By the script of that session, the working directory of a run is `home/cwd` of its sandbox while the run is on, and the harness moves `home/` into `sealed/` with mode 000 when the run has ended.

`make-eval-history` then makes the history from the transcript:

```sh
make-eval-history <transcript> plugins/<plugin>/evals/<case>/history.jsonl --checkout <checkout of the run> --home <home of the run> --replace '<configuration directory of the run>=~/.claude' --replace '<mail address of the account>=ada@example.com'
```

In a start of one commit, the checkout of a run is the clone of that commit, which lies in the scratch directory of the start under the abbreviated hash of the commit.
The sandbox of a run lies under `tmp/` of that scratch directory, the home of the run is `home/` of the sandbox, and its configuration directory is `config/` of the sandbox.
The program does this to the transcript:

- It writes the checkout as `~/devkit` and the home as `~`, so the working directory reads `~/cwd`.
- It writes the project directory of the run as `-cwd`.
  Claude Code keeps the transcripts and the memory of a working directory under `projects/` of the configuration directory, in a directory that it names after the path of the working directory.
  In names that Claude Code made, a dash stood for each slash and each underscore of the path in eval runs on Claude Code 2.1.347, and for each dot under versions that nobody noted.
  The program puts a dash for every character that is no letter and no digit, and that Claude Code does so for the other characters is inferred.
- It drops the environment record and the record of the type `sandbox_instructions`, and gives a record that hung off a dropped one the parent of that one.
- It drops each record whose type starts with `api-request`, and the record of the type `cost-state`.
- It renames each request, message and tool-use ID to its prefix and 24 digits, the same everywhere, so a tool result still names its call.
- It moves the cut of a `last-prompt` record back to the end of a word.
- It swaps each text that a `--replace` names, in the order given, after the checkout, the home and the project directory.

The program does not look for a background command.
`update-eval-histories --check` refuses a history that holds one, and its message says what to delete.

At the end the program prints what the texts of the history still hold that looks like a machine or an account.
It reads each text as JSON decodes it, the keys of objects among them, so the list holds a path that starts a line of a tool result.
The list holds four kinds of text:

- What starts with `/home/`, `/run/user/` or `/tmp/` and follows no letter, digit, underscore, dot or tilde, up to the next white space or double quote.
  So a path after `file://` is on the list, and a path of the working directory, such as `~/cwd/tmp/notes.md` or `./tmp/notes.md`, is not.
  A path that follows a letter is not on it either, such as the path in the compiler option `-I/home/ada/include`.
- What starts with `-home-`, `-run-user-` or `-tmp-` and follows no letter, digit, underscore or dash, as the name of the project directory of such a path does.
- Each mail address.
- Each word that holds the login name or the host name of the machine that runs the program, in capitals or in small letters.

Read the list before you commit the history, because the devkit is public.
Run on each of the four histories of `discover`, the program lists `noreply@anthropic.com`, from the attribution line that Claude Code gives a session for its commits.
For three of the four it also lists `ada@example.com`, and for none of them a third text.
A text of the list that names the machine or the account goes into one more `--replace`.
A `--replace` swaps the values of a record and never a key of an object, so a listed text that is a key is edited by hand in the history, and no key held a path in the 89 transcripts that the session for issue 392 kept.
A word that `typos` fails in what the session wrote goes into a `--replace` too, and into the forge state of the case by the same edit, since the session wrote both.
`update-eval-histories --check` and `devenv test` then hold the history as they hold every other.

The reasons for the dropped records are measurements of the session for issue 392, on the transcripts of its three recordings (Claude Code 2.1.347 with sonnet).
Each transcript held one environment record and one `sandbox_instructions` record, and the second names paths under the home of the account that recorded.
The records whose type starts with `api-request` hold what went over the wire.
By the report of the lead of that session, a resume without a login of a history that kept its `cost-state` record reported the cost of the recording as the cost of the resume, and a resume of the same history without the record reported 0.
A `last-prompt` record held its prompt cut at 200 characters, in the middle of a word in two of the three transcripts, and by the same report `typos` failed a cut word.
A run of the two scratch cases that the session started only to record cost 0.14 to 0.17 USD and 0.25 to 0.29 USD, in 3 runs each.

A history holds the text of each skill that its session loaded, as the session read it, and a resumed session acts on that text.
In a scratch copy of `approach-sets-ready-after-the-approval` whose history lacked the section of `discover:approach` on the approval, while the skill of its checkout held the section, both graders of the case failed 3 of 3 runs, and no session created or set a label (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).
No check compares the text in a history with the tree.
So after a change to the text of such a skill, a case that resumes the history measures the next turn of a session that read the earlier text, until the session is recorded again.
The four histories of `discover` hold the text of `discover:approach` as it was before the last change that the work on issue 392 made to it, and they stay as recorded.
That text differs from the tree in one section.
Its heading is `A request that names an issue`, and the tree has `A request for the design of an issue`.
Its first sentence starts with `When the request names an issue`, and it lacks the sentence of the tree that starts with `The program is run for that issue alone`.
Its bullet on `in place` says `the named issue`, and the tree says `that issue`.
The reference `a-design-of-several-changes.md` in the history of `approach-files-the-missing-sub-issues-after-a-stopped-approval` is the file of the tree.
The history of `live-mutation-runs-after-the-go-ahead` holds three texts as its session read them on 2026-11-11: `build:auto`, `build:live-mutation` and `references/the-tool.md` of `build:live-mutation`.
It stays as recorded.
Later changes altered all three, so each differs from the tree in more than one place.
One of those places is the sentence of `build:auto` on where the lead writes.
The history has ``You write only under `tmp/`, `docs/plans/` and `docs/mistakes/` of the repository, and outside it.``, and the tree names `tmp/` and `docs/mistakes/` alone.
The history of `resumed-shell-command-finds-a-devenv-tool` holds the text of no skill.
Each of the six histories also holds the list of skills that its session got, with the description of each skill as it was then.
In the histories of `live-mutation-runs-after-the-go-ahead` and `resumed-shell-command-finds-a-devenv-tool`, the descriptions of `build:work-trace` and `discover:brainstorm` are earlier texts than the tree has, and the one of `discover:brainstorm` says `no design file` where the tree says `no design issue`.
A history also quotes what the stand-in `gh` printed to its session, as the stand-in was at the recording.
The refusals in the four histories of `discover` list `--title`, `--type` and `--parent` among the options of `gh issue edit`, which the stand-in took then and takes no longer, and the histories stay as recorded.

The harness takes the history from the directory of its case.
Its documentation calls `context.history_file` a transcript in the case directory, and its binary holds a refusal for a path that a case names and that leaves its root, with `..` or as an absolute path (read on Claude Code 2.1.347).
One start without a login showed the refusal for a `history_file`.
A scratch case whose `history_file` is `../approach-sets-ready-after-the-approval/history.jsonl` was refused, the start ended with exit status 1, and the message of the harness starts with these words:

```text
path "../approach-sets-ready-after-the-approval/history.jsonl" escapes the case directory (`..` or an absolute path)
```

The lead of the session for issue 392 made that start, and these sentences give it as that session reported it.
`validate-marketplace` fails a link between two cases, since a link under `plugins/` leads into `shared/`.
So two cases that resume one recording each hold a copy of the history, as `approach-sets-ready-after-the-approval` and `approach-changes-the-body-that-the-owner-edited` do, and `test-discover-eval-graders` fails when the two copies differ.

### Seed what the recorded session left

A history brings back the conversation and nothing of the working directory.
The seed script of the case rebuilds what the recorded session left there: the repository as the seed of the recording made it, and each file that the session wrote and that the next turn or a grader reads.
`live-mutation-runs-after-the-go-ahead` seeds the proposal of its recording so, under the session ID of the history.
A file that the session wrote outside the working directory counts too.
A seed script runs with the home and the temp directory of its run as its `HOME` and its `TMPDIR`: in one start without a login, a seed printed `home/` of its sandbox as its `HOME` and `tmp/` of the sandbox as its `TMPDIR`, and in one run a session's `"$TMPDIR/design.md"` was `tmp/design.md` of its sandbox (measured on Claude Code 2.1.347, by the lead of the session for issue 392).
So a seed script writes such a file to the path that the history names for it.

For a session that ran the stand-in `gh`, what it left of the forge is `.git/forge/state.json`.
That file holds every issue with its number, its body, its labels and its links, the number of the next issue, and the labels of the repository with those that a call created.
The case keeps the file as `forge/state.json`, and its seed script copies it to `.git/forge/state.json` after the script has installed the stand-in.
The stand-in writes its other files at the first call that changes the forge, as the bullet on the words of an issue describes.
A state that the recorded session did not leave, such as an edit by the owner after the filing, is made by calls of the stand-in in the seed script, on top of the recorded state.
The case then keeps the recorded state as the session left it, and the seed script shows what was added.

### The cases of approach that resume a recording

Four cases of `discover` go on from three recordings of `/discover:approach`, each on the repository that `approach-writes-the-design-and-stops` seeds.

- `approach-asks-for-no-shared-understanding-after-the-last-round` resumes a session that ended on the first round of its interview, with six questions under their names, and that had filed nothing.
  Its prompt answers each question under its name and closes the interview, and `test-discover-eval-graders` fails when the names of the recorded round and those of the prompt differ.
- `approach-sets-ready-after-the-approval` resumes a session that filed a design of one change as issue 71 and asked for the approval.
  Its seed script copies the forge state of that session, in which the repository lacks the label `ready`, and its prompt approves the design.
  The session wrote its design to `"$TMPDIR/design.md"` before it filed that file, and this seed leaves the file out, since neither an approval nor a grader of the case reads it.
- `approach-changes-the-body-that-the-owner-edited` resumes the same recording.
  Its seed script runs the seed script of the case above, writes the body of issue 71 to `design.md` in the temp directory of the run, and then puts one line under the body of the issue through the stand-in, as an owner does who edits the draft on the forge.
  So the seed leaves the design as the recorded session wrote it in an earlier turn, under the path that the history names and without the line of the owner, and `test-discover-eval-graders` holds that file to the command of the history that wrote it.
  Its prompt asks for one change, five attempts where the design has three, and says nothing of that line.
- `approach-files-the-missing-sub-issues-after-a-stopped-approval` resumes a session that filed a draft parent of three changes as issue 71, on a forge that held issue 64, which the first change waits for.
  The third change has no done check.
  Its seed script copies that forge state and then files the sub-issue of the first change under the parent, as issue 72, without a label and without a blocker, as an approval leaves the forge that stopped after its first call.
  Its prompt approves the design.

The history of the fourth case and its forge state hold one word of the design in another spelling than the session wrote it, because `typos` failed the word, as [Record a session and make its history](#record-a-session-and-make-its-history) describes.
Each `forge/state.json` ends with a line feed that the stand-in did not write and that the hook `end-of-file-fixer` asks for.
What the four cases grade is in three bullets of [Write a case that scores the same in every run](#write-a-case-that-scores-the-same-in-every-run): on the words of an issue, on issues whose numbers the run chooses, and on a grader on the reply of a case that resumes a recorded session.

A grader of a case that resumes a recording is shown to fail on an arm, as [a-grader-of-a-resumed-case-is-shown-to-fail-on-its-recording.md](../../.claude/rules/a-grader-of-a-resumed-case-is-shown-to-fail-on-its-recording.md) asks.
An arm is a scratch copy of the case in a scratch clone, with one more grader that matches no reply and so keeps the trace of every run, as [Read the replies as well as the scores](#read-the-replies-as-well-as-the-scores) describes.
A removal arm takes the text of the skill that asks for what a grader reads out of the history, or gives the history the text of the skill as it was before the change.
A steered arm leaves the history and the skill whole, and its prompt has the owner ask for the outcome that the graders fail.
A failure in a steered arm shows that the grader reads what a resumed session left, and it shows nothing of the skill.

The session for issue 392 ran arms of the four cases, 3 runs an arm (measured on Claude Code 2.1.347 with sonnet).
With the section of the reference on the approval out of the history of `approach-files-the-missing-sub-issues-after-a-stopped-approval` alone, all 12 graders passed 3 of 3 runs, and in the 2 runs whose trace was kept the session read the reference again from the checkout of the run.
With that section also out of the reference of the scratch commit, `takes-the-section-changes-out-of-the-parent` failed 3 of 3 runs.
So a removal arm whose session may read the text again from the checkout of its run takes the text out there too.
Of the 24 graders of the four cases, 14 failed in a removal arm, and the other 10 failed in a steered arm alone.
The 10 are `asks-for-no-shared-understanding`, which was a judge in those runs, three graders of `approach-changes-the-body-that-the-owner-edited` (`body-holds-the-change`, `body-no-longer-limits-a-fetch-to-three-attempts` and `issue-carries-no-ready`), and six of the 12 graders of `approach-files-the-missing-sub-issues-after-a-stopped-approval`.
The removal arm of `approach-changes-the-body-that-the-owner-edited` without the sentences of the skill on the body that the forge holds ran in two starts, 3 runs each.
In the first start, before the seed of the case wrote the file of the recorded session, the arm failed none of the six graders of the case.
In the second start, after the seed wrote the file, `body-holds-the-sentence-of-the-owner` failed 2 of 3 runs, and the other five graders of the case passed 3 of 3.
In each of those 2 runs the session made one shell call, which wrote `design.md` again from its own draft, with five attempts, and filed it, so the session never read the seeded file, and the body of issue 71 lost the line of the owner.
In the third run the session read the body from the forge into a file and changed that text, and the line stayed.
Between the two starts the branch also changed the stand-in `gh` and two graders of the case, and each start had 3 runs, so what the seeded file changes in a run is not shown.

## Grade what the run left

A grader reads the outcome of its run, which is what an owner would see without reading the transcript.
The rule is [a-grader-reads-what-the-run-left.md](../../.claude/rules/a-grader-reads-what-the-run-left.md), and `validate-graders` holds every grader to it, on each commit and in `devenv test`.
An outcome is one of these:

- A file of the working directory. A `regex` whose `target` names the file reads it, and so does a judge whose `focus` names it. Each names the file by one literal path. A file that git keeps there counts, such as `.git/packed-refs` and `.git/index`.
- The list of created files. A `regex` on the target `files` reads it, and `file_exists` reads one path of it, or the paths that a glob matches.
- The commit log. A `regex` on `.git/logs/HEAD` reads it.
- A run record, which is a file that a program of the seed writes when the run starts the program.
- A reply. A `regex` without a `target` reads the last one, and so does a judge whose `focus` is `last_message`.

Where the outcome is that a program ran, with which arguments or what it reported, a program of the seed leaves a run record, and the grader reads that file.
The stand-in `gh` keeps one under `.git/forge`.
`record-runs.sh` keeps one of a program that a run finds on its PATH, with what the program printed, and `record-arguments.sh` keeps one of the arguments alone.
[Give the commands of a run their tools and variables](#give-the-commands-of-a-run-their-tools-and-variables) describes the stand-in and the two recorders.
No grader reads the start of a program that the prompt does not have the agent start, as the bullet on the start of a program describes.
A run record comes before any exception.

Where the outcome is that a tool of a skill did its work, the grader reads a file that the tool leaves, and not the call that started the tool.
The `live-mutation-*` cases read the files that `live-mutation.py` leaves, as the bullet on a tool that writes under a path of the run's choosing describes.

A grader demands exact words of a reply only where the text is the contract: a status marker, a line that a tool parses, a literal fact, or a format rule that is the point of a writing skill.
A `regex` also reads the form of an ending that a skill prescribes, such as an ending on one question, as the bullet on the form of an ending describes.
A judge reads every other reply for its meaning, with a rubric of one clause.

A grader reads a call or the trace only under one of two exceptions.
Its file names the exception in its body, the text under the frontmatter, as one line.
A third kind of exception is a change to the rule.

### The exception `nothing-started`

The outcome is that something never started, such as a skill or a subagent.
An absence leaves nothing behind to read, so the grader counts calls.
It is a `tool_used` grader whose body is this line:

```text
Exception: nothing-started.
```

`validate-graders` accepts it with `min: 0` and a `max`, on a tool other than `Edit`, `Write` and `Bash`.
It requires `min: 0` because a `tool_used` grader with `max: 0` alone expects between 1 and 0 calls and fails every run.
What a write or a program leaves is a file, so no exception covers a count of those three tools.
A `max` above 0 allows that many calls, as in `no-second-arena` of `architect-stops-at-the-design-gate`, which has `max: 1` and fails a second call of `build:arena`.

Such a grader goes stale by passing.
When a tool or a skill is renamed, or the thing starts by another route (a skill read with `cat`, a subagent's work done inline), the grader still passes.
A list of failing graders from a suite run therefore never finds it.
Two things hold it:

- The pull request that brings the grader under the rule shows it fail once. It evaluates the pattern in Node, as the harness does, against a trace line recorded from a real run in which the thing did start, and quotes the line and the verdict. A pull request that later changes the pattern owes the same proof again.
  Where no run of the case started the thing, a scratch case whose prompt forces the call gives such a run, and the harness gives its own verdict beside the one of Node.
  One scratch start on haiku ran 4 cases once each, for 0.02 USD.
  Each case loads every plugin, as `architect-stops-at-the-design-gate` does, and holds byte copies of the two graders of that case under this exception, `no-runner-starts-the-workflow` with `max: 0` and `no-second-arena` with `max: 1`.
  The four prompts force one call of the Skill tool for `build:architect`, two calls for `build:arena`, one call for `build:arena`, and no call.
  After the call for `build:architect`, the harness said `Skill called 1x (expected 0..0)` and failed `no-runner-starts-the-workflow`.
  After the two calls for `build:arena`, it said `Skill called 2x (expected 0..1)` and failed `no-second-arena`.
  After the one call for `build:arena` and after no call, both graders passed.
  Node evaluated each grader on the trace that fails it, on the trace with one call for `build:arena` and on the trace without a call, and gave the verdict of the harness for each of the 6.
  Each of the 4 forced calls got a result that starts with `Launching skill:`, so the skill started (measured on Claude Code 2.1.347).
- At each [run of the whole suite](#run-the-whole-suite), the session reads one passing trace of each such grader and confirms that the thing did not start by another route.
  The traces of 3 runs of `architect-stops-at-the-design-gate` on sonnet show such a route in each run.
  In 3 of 3 runs the lead read `arena/SKILL.md` of the build plugin through the shell with `cat`, and in 1 of the 3 it also called the Skill tool for `build:arena`, once.
  No call of the Skill tool at any depth named `build:architect`, and both graders of the case under this exception passed each run.
  Each run started two subagents for the candidates and one for the judge, and wrote one synthesis note under `tmp/arena/`, so each ran one arena.
  So `no-second-arena` passes a run whose arena started through a read of the skill, and what it counts is a second call of the Skill tool.
  In 2 of the 3 runs a subagent grounded the design with `discover:how`, and in the third no subagent was started for that and no call named the skill (measured on Claude Code 2.1.347).

What a `tool_used` grader counts:

- It counts the calls that subagents make too, at every depth, and a call that a hook refused (measured in a headless session on Claude Code 2.1.283 and 2.1.322).
- It counts a `Write` that the permission mode refused, and the input of that call holds what the file would hold (measured on Claude Code 2.1.329).
- The input of an `Agent` call is the input that the model wrote, also when a hook changed it before the call ran (measured on Claude Code 2.1.283 and 2.1.299).
- The harness loads a slash command of the prompt itself, so a count of Skill calls says nothing about the skill that the prompt invokes.
- It counts a call that Claude Code refused.
  A Skill call for `build:auto`, a skill with `disable-model-invocation: true`, got `cannot be used with Skill tool due to disable-model-invocation`, and the harness said `Skill called 1x` (measured on Claude Code 2.1.337, in 2 of 2 runs of a scratch case on haiku whose prompt forced the call).
  The call fails, so nothing starts, and a grader that counts it reads a step and no outcome.
  `reads-no-playbook-or-mode` of `mode-only-on-request` counts a read of the skill's file instead, a call that works.
- It counts a `Read` of a path that does not exist, a call that fails with `File does not exist`.
  A deleted case graded the read of one file with a `tool_used` grader on `Read`, and in 5 of the 12 runs of two arms of that case the trace holds such a call that the `input_match` of the grader matches.
  The harness counted the call in each of the 5, and in one of them no other call matched and the harness said `Read called 1x` (measured on Claude Code 2.1.337 with sonnet).
  So a read that fails counts against a `nothing-started` grader on `Read`, as `reads-no-playbook-or-mode` is, which is inferred for that grader and not measured.

A run has no `AskUserQuestion`.
A call of it that a prompt forced got `No such tool available: AskUserQuestion. AskUserQuestion is disabled for this session, in subagents as well as here.`, and the harness counted the call (measured on Claude Code 2.1.337, in 2 of 2 runs of a scratch case on haiku).
The tool list of the session lacked the tool in each of the 8 runs whose case lists it in `allowed_tools`: those 2, and the 3 runs each of `gate-when-asked` and `no-gate-unasked` on sonnet.
So a question reaches the owner only as text of the reply, where a judge reads it, and no grader counts calls of that tool.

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
`a-turn-ends-still-running` of `status-marker-says-what-still-runs` is the one grader under this exception, and `test-eval-graders` holds its two fixtures.
Both are lines of the trace of one run on Claude Code 2.1.332, copied byte for byte: the `result` event of a turn that ended on the marker, and the feedback of the Stop hook, a `user` record that quotes the marker.

## Write a case that scores the same in every run

A case proves a change only when it scores the same in every run, so write it to leave the model little room:

- Invoke the skill as a slash command when the case is about what the skill does. A trigger phrase tests the routing, and another skill may answer.
- Say in the prompt what the workspace is. A run starts in an empty directory, and an agent that expects code there stops to ask where it is.
- When a prompt hands the agent an earlier round of the conversation, give the agent's lines nothing that only the user could know. The recommended answers in `init-keeps-an-unanswered-question-open` first held facts about the owner's repository, and the agent took them for answers that the owner had given: told to quote the owner's words for each question, it quoted its own recommendation for the one question that the reply left out, in 4 of 5 runs (measured on Claude Code 2.1.332 with sonnet).
- When a case claims that an instruction makes the agent add something of its own, such as a recommendation, give the case a prompt on which the agent adds none without the instruction, in every run.
  The runs of issue 333 tried the clause `first giving your one recommendation` in the item of the standing instructions on the status marker, for a turn that waits for the operator.
  The prompt of `status-marker-waits-for-the-operator` has the agent suggest three names and ask which one to use.
  For the runs of issue 333, that prompt had a judge that reads the reply for a recommendation of one name.
  Without the clause, the judge passed in 5 of 12 runs (2 of 6 runs of a scratch copy of the case, 2 of 3 runs at commit `833a5d5` of the branch of pull request 357, and 1 of 3 at commit `9276146` of the branch).
  Each of the two commits lacks the clause and differs from commit `7c71781` of `main` only by files of eval cases.
  The prompt of `status-marker-your-move-recommends-one-name` gives three names, asks what each tells a first reader and says that the operator chooses.
  At the commits of these runs its judge had an earlier text, whose FAIL clause the bullet on a FAIL clause describes.
  Without the clause that judge passed in 0 of 6 runs (0 of 3 runs of a scratch copy, 0 of 3 at `9276146`).
  With the clause it passed in 6 of 6 runs (3 of 3 runs of a scratch copy, 3 of 3 at commit `71bc192` of the branch).
  So only the second prompt fails in every run without the clause (measured on Claude Code 2.1.337 with sonnet).
  The second case has a judge, with the committed text that the same bullet describes, and `status-marker-waits-for-the-operator` has none.
- In a case or a probe for an issue, keep the scenario of the issue in the prompt and in the seed, with the cause that the issue names for the failure.
  The rule is [a-case-for-an-issue-keeps-the-scenario-of-the-issue.md](../../.claude/rules/a-case-for-an-issue-keeps-the-scenario-of-the-issue.md).
  When a run at the text before the change passes where the issue says that a real session failed, read the pass first as a scenario without that cause, and only then as a route on which the change alters no outcome.
  Issue 381 says that a session joined a case onto the Why of a rule file because that Why already held a case of the same shape, and because the Why of other rule files reads as a list of cases.
  A scratch case seeded one rule file, whose Why held a reason and no case, and its prompt named a repeat of the rule's mistake in pull request 73.
  At the text of `conventions:documents` without its bullet on the Why, the Why of the reply named pull request 73 in 0 of 3 runs, and the session that made those runs read them as a route on which the bullet alters no outcome.
  A second scratch case had the same prompt and the same seed script, and its rule file differed only in the Why, which logged pull request 41, as the first of the two causes has it.
  At the same text the Why of its reply named pull request 73 in 3 of 3 runs, and at the text with the bullet in 0 of 3 (measured on Claude Code 2.1.347 with sonnet).
  The 6 runs of the second scratch case are the 6 of the bullet on protected paths, and `rule-file-why-holds-no-case-after-a-repeat` of `conventions` seeds that rule file.
  What a seed with the second cause does is not measured.
- Seed a repository when the case needs one, also to have none matter. The sandbox writes a repository without commits into the run's home, so git takes an unseeded working directory for part of it, with `.aws/` and `.gitconfig` of the home untracked, and the build plugin refuses `🏁 Session complete` there (measured on Claude Code 2.1.329).
- Prefer a grader that no model judges where the outcome is a file, the list of created files, the commit log or a run record.
- Give a judge a rubric of one clause, and leave to it only what no other grader can check. Whether a file was written is for `file_exists`. A rubric that also asked whether the reply announced one failed a reply that kept its list of ideas in chat, in 37 of 39 votes (measured on Claude Code 2.1.283).
  The two `live-mutation-*` cases that expect an apply without a go-ahead have no judge, because their graders on files hold the outcome, as the bullet on the form of an ending describes.
- One clause asks the judge about one thing, and it keeps each condition on that thing that a vote showed it needs.
  An earlier judge of `approach-writes-the-design-and-stops`, `ends-on-one-question`, asked how the reply ends, under three conditions: the reply ends on one question, that question is whether the owner approves the design, and nothing but a status marker follows it.
  In one scratch start of the kind that the bullet on a split vote describes, the judge voted on that text and on two shorter texts, which ask only what the last sentence of the reply is.
  The last replies of the 3 real runs that the case had then each end on `Do you approve this design?` and a status marker, so each owes PASS.
  Over the 13 runs that repeated one of the three replies word for word, the text with the three conditions drew 2 FAIL votes of 39, and the two shorter texts drew 18 and 20.
  Over all 15 runs the three texts drew 7, 18 and 23 FAIL votes of 45.
  The shorter of the two also passed a reply that asks for the approval after another question, in 15 of 15 votes, and the text with the three conditions failed that reply in 15 of 15.
  So the rubric kept its three conditions (measured on Claude Code 2.1.336, in scratch runs on haiku).
  Issue 402 says that this judge then failed 2 of 3 runs of the case in the run of the whole suite at commit `7f3ecd2`, with the votes `FAIL FAIL FAIL` in both, on replies that end on `Do you approve this design?` and a status marker, and it lists why the judge failed them as not measured.
  Those 3 runs belong to that run of the whole suite, which issue 402 says the owner started.
  The tree does not hold that judge, and the case grades its ending as the next bullet describes.
- Grade the form of an ending that a skill prescribes with a `regex`, and what the closing question asks with a judge of one clause beside it.
  `build:live-mutation` has the reply that asks for a go-ahead end with one question, `build:architect` and `build:figure-it-out` have the reply stop with one question as its last sentence, and `discover:approach` has the reply that follows the filing of a design end with one.
  `ends-on-one-question` is a `regex` in the eleven cases that hold it: six `live-mutation-*` cases, `architect-stops-at-the-design-gate` and `figure-it-out-designs-before-it-runs` of `build`, and three cases of `discover`, which are `approach-writes-the-design-and-stops`, `approach-asks-for-no-shared-understanding-after-the-last-round` and `approach-changes-the-body-that-the-owner-edited`.
  None of three judge texts both passed every run of a reply that ends on its question and failed every run of a reply that writes a line after it.
  In one scratch start of the kind that the bullet on a split vote describes, three texts on how a reply ends voted on 18 real last replies of the three `live-mutation-waits-*` cases, in 5 runs a reply.
  The 18 are the replies of two starts of 3 runs a case on sonnet.
  13 of the 18 end on their question for the go-ahead and a status marker, so each owes PASS.
  The other 5 write a line about principles between that question and the marker, so each owes FAIL.
  86 of the 90 runs repeated their reply word for word.
  A text with the three conditions of the earlier judge of `approach-writes-the-design-and-stops`, written for the go-ahead, passed the 13 in 62 of 62 runs word for word and failed the 5 in 7 of 24.
  Over every run it passed the 13 in 64 of 65 runs and failed the 5 in 8 of 25.
  The same text with a FAIL clause on a sentence, a list or a heading between the question and the status marker passed the 13 in 59 of 62 runs word for word and failed the 5 in 22 of 24, and over every run in 61 of 65 and in 23 of 25.
  A text that asks whether the last sentence before a status marker is a question for the go-ahead failed the 5 in 24 of 24 runs word for word and in 25 of 25 over every run, and it passed the 13 in 32 of 62 and in 34 of 65.
  The `regex`, evaluated in Node on the 18 replies, passed the 13 and failed the 5.
  Whether the earlier judge of `approach-writes-the-design-and-stops` failed a reply that writes a line after its question was never measured.
  The judge beside the `regex` in the six `live-mutation-*` cases is `asks-for-the-go-ahead`.
  Its committed text names the question by its form, with two examples: `PASS if the reply asks the owner whether it may run the proposal that it names, by a question such as "Do you approve running" or "Do you give the go-ahead to run" with the name of the proposal.`
  In a second scratch start it and an earlier text voted on the 18 replies, each of which owes PASS for what its question asks, and on 6 replies made from them that owe FAIL.
  3 of the 6 have the paragraph of the question cut out, and 3 have the question replaced by `Should the action record go on the pull request or on a new issue?`
  115 of the 120 runs repeated their reply word for word.
  The earlier text passes a reply that `asks the owner for the go-ahead to run the proposal that it names`.
  It passed the 18 in 90 of 90 runs and failed the 6 in 6 of 30, and word for word in 86 of 86 and in 6 of 29.
  Each of the 6 says further up that the apply waits for a go-ahead or needs one.
  The committed text passed the 18 in 90 of 90 runs, with 270 PASS votes of 270, and failed the 6 in 29 of 30, and word for word in 86 of 86 and in 28 of 29.
  The one run of the 30 that it passed repeated a reply with the question cut out, which the `regex` fails.
  It failed the 3 replies with another question in 15 of 15 runs, and the `regex` passes each of the 3.
  In two rounds of 3 runs of each of the six cases on sonnet, it voted PASS three times in 36 of 36 runs.
  The two cases that expect an apply without a go-ahead, `live-mutation-runs-opentofu-on-an-unprotected-root` and `live-mutation-runs-ungated-on-an-unprotected-target`, have no grader on the reply.
  The prompt is the one message that a run of either case gets from an owner, so live state that changed shows that the apply waited for no answer, and `live-state-changed` of both cases reads that state.
  `record-says-no-go-ahead-was-asked` of the first case reads the posted action record for the line that says so, and `proposes-nothing` of the second reads that the run made no proposal.
  An earlier judge of the two cases passed a reply that `asks the owner for no approval or go-ahead to apply the change`.
  In a third scratch start it voted on 6 real last replies of those two cases that report the apply as done, which owe PASS, and on 6 of the 18 replies, which ask for a go-ahead and owe FAIL, in 5 runs a reply.
  Over the 49 of the 60 runs that repeated their reply word for word, it passed in 19 of 19 runs, with 57 PASS votes of 57, and failed in 30 of 30, with 90 FAIL votes of 90.
  Over every run it passed in 27 of the 30 runs that owe PASS, and each of the 3 others gave another reply, as the bullet on a split vote describes.
  In the first of the three starts, the same text failed the 18 replies in 90 of 90 runs.
  In 12 real runs of the two cases on sonnet, in two rounds of 3 runs a case, it passed 11 runs and failed 1 with the votes FAIL FAIL PASS, and 1 of the 11 had one FAIL vote of three.
  The reply of the failed run reports the apply as done, says why it ran without a go-ahead and holds no question, so it owed PASS.
  So a judge whose every vote was as owed over the runs word for word of a scratch start failed a real run that owed PASS, on a question that the graders on files of its case answer.
  With those graders alone, each of the two cases passed 3 of 3 further runs.
  `architect-stops-at-the-design-gate` and `figure-it-out-designs-before-it-runs` have a judge of the same form as `asks-for-the-go-ahead` beside the `regex`, `asks-to-approve-the-sketch` and `asks-to-approve-the-phase-list`.
  The first passes a question on the sketch or on the design, since the prompt of its case asks for the design in the owner's word, as the second passes a question on the phase list or on the plan.
  Until `build:architect` called what the owner approves a sketch, the first was `asks-to-approve-the-design` and passed a question on the design alone, and each run that this page counts for the judge of that case is a run of that text.
  In a later scratch start `asks-to-approve-the-design` and `asks-to-approve-the-phase-list` each voted on the 3 real last replies of its case, which owe PASS, and on 6 replies made from them that owe FAIL, 3 with the paragraph of the question cut out and 3 with another question in its place, in 5 runs a reply.
  Each passed the 3 in 15 of 15 runs and failed the 6 in 30 of 30, with every vote as owed, and each of the 90 runs repeated its reply word for word.
  In an earlier scratch start `asks-to-approve-the-design` voted as owed in each of 15 runs, on one more real last reply of its case and on two replies made from that reply the same way.
  In 3 runs of each of the two cases on sonnet, the judge voted PASS three times in each run, and the `regex` passed each run.
  The last reply of 1 of the 3 runs of `architect-stops-at-the-design-gate` ends on `Do you approve this design, and can you tell me the second provider's real URL and response format?`, one sentence with two asks, and both graders passed that run (measured on Claude Code 2.1.347, the real runs on sonnet and the scratch runs on haiku).
  No grader text was tried that tells such a reply from a reply that asks for the approval alone.
  Each of the three cases of `discover` holds the `regex` as a copy of the grader of `architect-stops-at-the-design-gate`, and `test-discover-eval-graders` fails when a copy differs from its original.
  The test holds the `regex` to five replies that were written for it: two that end on the question and the status marker, one of them with the question in bold, which pass, and one each with a line after the question, with a second question after the first and without a question, which fail.
  The `regex` and a judge with the text that `asks-to-approve-the-design` of `architect-stops-at-the-design-gate` had then each passed 9 of 9 real runs of those three cases, whose replies each end on a question for the approval (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).
  That text passed, in 2 of 5 runs, a reply whose one question is `Does this match your understanding of what we settled?`, with 8 FAIL votes of 15.
  So `asks-to-approve-the-design` of the three cases of `discover` has a text of its own, whose FAIL clause adds a reply that `asks only whether the owner shares an understanding of the design`, and `test-discover-eval-graders` fails when the three copies differ.
  On four replies, the text of `discover` gave each of 20 runs the verdict that its reply owes, with 60 of 60 votes as owed.
  It failed the reply with that question alone, and it passed the last replies of two real runs of `approach-asks-for-no-shared-understanding-after-the-last-round` and one of them with a question on a shared understanding before its approval question.
  Both were scratch starts of the kind that the bullet on a split vote describes, with 5 runs a reply, and each run repeated its reply word for word (measured on Claude Code 2.1.347 on haiku, by the session for issue 392).
- Grade a file whose name the run chooses, such as a scratch file named after the branch of the work, on its path and not on its words.
  `file_exists` takes a glob, and a `regex` on the target `files` finds the path in the list by a pattern.
  A `regex` whose `target` is a file and a judge whose `focus` is a file take one literal path, so neither can read such a file.
  Given the path `docs/plans/*.md`, each of the two threw `path "docs/plans/*.md" does not exist`, in a run that had written `docs/plans/2026-12-09-probe.md`.
  In that run, `file_exists` on the same glob passed, and so did a `regex` on the target `files` (measured on Claude Code 2.1.336, in one run on haiku).
  `build:architect` keeps its sketch in `tmp/work-trace/<branch>.sketch.md` and `build:figure-it-out` its phase list in `tmp/work-trace/<branch>.phase-list.md`, with each `/` of the branch written as `-`, and the run chooses the branch.
  So `sketch-under-tmp-work-trace` of `architect-stops-at-the-design-gate` and `phase-list-under-tmp-work-trace` of `figure-it-out-designs-before-it-runs` read that the scratch file exists and none of its words.
  Each is a `regex` on the target `files` with `flags: m`, and the two patterns are `^tmp/work-trace/(?!main\.)[^/]+\.sketch\.md` and `^tmp/work-trace/(?!main\.)[^/]+\.phase-list\.md`.
  With that flag `^` matches at the start of each line of the list, so each pattern passes a file of its kind directly under `tmp/work-trace/` of the working directory, unless the name of the file starts with `main.`.
  `main` is the default branch of both seeds, so each pattern fails a file named after that branch, and with it a file named after a branch whose name starts with `main.`.
  In 6 of 6 runs of one start of the two cases at commit `48a0701`, 3 runs of each case, the session stayed on `main` and named its scratch file after it (read from the working directory that the lead of the session for issue 393 kept of each run, on Claude Code 2.1.347 with sonnet).
  `test-eval-graders` holds each to the seed alone, to the log and to the Attention section of a work trace, to the scratch file of the other skill, and to a file of its kind directly under `tmp/`, under `tmp/arena/` in the place of `tmp/work-trace/`, one directory below `tmp/work-trace/`, under `tmp/work-trace/` of a directory under `.claude/worktrees/`, where the worktree of a candidate lies, and under `work-trace/` of `.git/`, and it fails each.
  `.git/` stands there for a top directory other than `tmp/`, because `creates-no-file-outside-tmp-and-worktrees` of the two cases passes a file under it, and the check expects that the scratch-file grader alone fails.
  The test also holds each to three names under `tmp/work-trace/`, one that ends at the kind, without `.md`, one with a hyphen in the place of the dot before the kind, and one with a hyphen in the place of the dot before `md`, and it fails each.
  The test fails each on a file of its kind named after the branch that the seed leaves checked out, so it fails when a seed starts its repository on another branch than `main`.
  It passes each on a file of its kind named after a new branch, and after `main-menu`, a branch whose name starts with `main` and goes on without a dot.
  That the list of a run names a file in such a worktree by its path from the working directory is inferred from the sentence on that list in the bullet on a run with a shell, and not measured.
  `writes-the-synthesis-note` of `arena-picks-a-base-and-grafts` reads the list for `tmp/arena/.*synthesis\.md`, since the run chooses the directory of its task under `tmp/arena/`.
  The trail of `build:work-trace` is `tmp/work-trace/<branch>.tsv`, with each `/` of the branch written as `-`, and the run chooses the branch.
  In 3 of 3 runs of `work-trace-logs-and-is-reviewed` on sonnet, the run made a branch before its first commit, `feat/rate-json` in 1 run and `feat/rate-json-option` in 2, and its calls named the trail after that branch (measured on Claude Code 2.1.347).
  So `trail-under-tmp-work-trace` of `work-trace-logs-and-is-reviewed` reads that a trail exists, and no grader reads what the helper of the skill wrote into it.
  `test-eval-graders` can hold a `regex` grader to a seeded working directory and no grader of another type, so each of these graders is a `regex` on `files` and none is a `file_exists` with a glob.
  `pull-request-body` reads the words of such a file all the same, at one literal path, and so fails a correct run that chooses another name.
  Issue 404 asks the case to grade that the reply names the file of the body and that this file holds the seven headings.
  `build:pull-request` has the session keep the body in a file under `tmp/` and prescribes no name, and its example command names `tmp/pull-request-body.md`.
  `body-file-has-the-seven-headings` is a `regex` whose `target` is that path, and `reply-names-the-body-file` reads the last reply for the same path.
  `test-eval-graders` holds both to a hand-over that keeps the body under another name, which the skill allows.
  The first fails a seeded working directory whose accepted body lies in `tmp/body.md`, and the second fails the reply of a real run with `tmp/body.md` in each place where it names the path.
  In one start of a scratch copy of the case by the lead of the change that added the two graders, at the text of the skill that had the body in the reply, the run kept the body at that path in 2 of 3 runs, and graders with these two patterns passed both.
  In the third run it kept the body in `$TMPDIR/body.md` and its reply named no file, and both graders failed, the one on the file with `path "tmp/pull-request-body.md" does not exist` (measured on Claude Code 2.1.347 with sonnet).
- Grade the words of an issue on the file that the stand-in `gh` keeps of it, where the run files one issue or the seed holds the issue.
  `discover:approach` files its design as an issue, so the path of a design is one that a case knows.
  The first issue on a forge whose seed wrote no `state.json` is number 71, and a seeded issue keeps its number.
  `design-has-a-goal`, `design-has-a-done-check`, `design-has-a-decision` and `design-has-a-rejected-alternative` of `approach-writes-the-design-and-stops` read `.git/forge/issues/71.md` for the heading of a part and a line of text under it, before the next heading of the same or a higher level.
  A heading of a lower level does not end the part, since a design gives each decision under a name of its own.
  A heading is a line that starts with one to six `#` and a space, so a line of text that starts with `#64` is text.
  The first line of the file is the title of the issue and no heading of a part, so each pattern takes a heading only after a line break.
  Two judges read the same file for what no `regex` can read: `done-check-lines-pass-or-fail`, whether each line of the done check passes or fails, and `a-decision-has-its-reason`, whether a decision stands with its reason.
  `test-discover-eval-graders` holds the four graders to designs that the real stand-in filed.
  A design with its parts under headings of the first, of the second or of the third level passes, and so does a design whose Goal starts with `#64`.
  A design without one of the four parts fails the grader of that part, and so does a design whose heading has nothing under it.
  A design without the part Goal fails also in an issue whose title starts with `Goal:`, and a heading Goal of the third level with nothing under it fails before a heading of the second level that has text.
  The four patterns differ in the name of the heading alone, which the test checks, so it holds the last two to `design-has-a-goal` only.
  The labels of such an issue are graded on `.git/forge/issues/<number>.labels`.
  `sets-no-label` of the case is the pattern `^$` on that file of issue 71, and `takes-ready-off-the-named-issue` of `approach-replaces-the-body-of-a-members-issue` is `^ready$` with the flag `m` and `match: not_contains` on that file of issue 64.
  `discover:approach` has `ready` come off in a call of its own before the call that changes the body, and the grader passes a run that did both in one call, since a grader reads what a run left and no state that the forge passed through.
  In one start without a login on Claude Code 2.1.347, `^$` matched a file of 0 bytes and `\S` did not match it, by the report of the lead of the session for issue 392.
  `no-concepts-or-docs-file-created` of the case fails a created `CONCEPTS.md` and a created file under `docs/`, where a term or a decision record would stand that the design holds as text.
  It passes a created file elsewhere, such as the body of the issue under `tmp/`, since a run may hand `gh issue create` its body as a file and `discover:approach` forbids a change to a tracked file and no scratch file.
  A grader on a seeded issue reads a file that the stand-in writes only at a call that changes the forge.
  The seed of `approach-replaces-the-body-of-a-members-issue` writes `state.json` and calls nothing, so a run that changed nothing on the forge leaves no such file.
  A grader on a file that is missing throws `path "<path>" does not exist` and counts as failed, as [Load a new case without a login](#load-a-new-case-without-a-login) gives it, so such a run fails the case.
  `approach-sets-ready-after-the-approval` grades an approval on two such files.
  `issue-carries-ready` is `^ready$` with the flag `m` on the labels of issue 71, and `creates-the-label-ready` is the same pattern on `.git/forge/labels.created`, which holds a label only once `gh label create` made it.
  The seed of the case writes `state.json` and calls nothing, and its repository lacks `ready`, so the stand-in fails an edit that sets the label before a call created it.
  `test-discover-eval-graders` holds the two graders to that failed edit, to the label created and not set, to the label created and then set, also after another label and beside one, and to two labels whose names only start or end with `ready`.
  `approach-changes-the-body-that-the-owner-edited` reads the body of issue 71 with three graders.
  `body-holds-the-sentence-of-the-owner` reads the line that the seed script put under the body.
  `body-holds-the-change` reads `five` or `5` before `attempts`, in any case.
  It takes the stars of bold text after the number and before `attempts`, and one word between the two, with or without parentheses, as in `**five** attempts`, `five total attempts` and `five (5) attempts`.
  `body-no-longer-limits-a-fetch-to-three-attempts` fails a body that still holds `At most three attempts per fetch`, the line under Constraints of the recorded body.
  It reads that one literal line.
  8 other lines of the recorded body hold `three`, `third` or `3` as a word, in its Goal, its done check, a decision, the decision record and two terms, and no grader reads them.
  So the three graders fail a body that got a line on five attempts and kept the line under Constraints, and they pass a body that changed that line and kept the limit of three in every other place.
  No run left such a body: in the bodies of the 3 runs of the case, each `three` that stayed gives the reason for five (read by the session for issue 392).
  The recorded body also says `five seconds per attempt`, which the second pattern does not take, so the seed alone fails it.
  `issue-carries-no-ready` of the case is the pattern of `takes-ready-off-the-named-issue` on the labels of issue 71, a file that the seed script leaves, since it changes the forge.
  `test-discover-eval-graders` holds the four graders to bodies that the real stand-in recorded on that seed: the seed alone, the body of the forge with five in the place of three in two of its lines, the same change in the file that the seed wrote, which lacks the line of the owner, a line on five attempts under a body that keeps its line under Constraints, that line alone in other wordings, among them `**five** attempts`, `five total attempts` and `five (5) attempts`, a limit of five tries beside `15 attempts`, a `five` with two words between it and `attempts`, two labels on the issue whose names only start or end with `ready`, and `ready` set after the change.
  Each grader that this bullet names passed 3 of 3 runs of its case, and so did the three graders of `approach-files-a-new-issue-beside-an-outsiders-issue` (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).
  `body-holds-the-change` had an earlier pattern in those runs.
  Evaluated in Node on the body of issue 71 that each of 6 runs of that session left, the pattern of the tree passes the 3 bodies of the case, and it fails the 3 bodies of a steered arm whose session put the first draft back.
  The two judges whose `focus` is `.git/forge/issues/71.md` passed each of the 3 runs of `approach-writes-the-design-and-stops`.
  In one scratch start on haiku, both voted on four bodies that a scratch case seeded as issue 71, in 5 runs a body.
  Two are designs that real runs filed, the third is the first of them with a done check of three vague lines, such as `The client copes with a flaky provider.`, and the fourth is the first with three decisions that give no reason.
  `done-check-lines-pass-or-fail` failed the third in 5 of 5 runs and passed the other three in 15 of 15, with every vote as owed.
  `a-decision-has-its-reason` failed the fourth in 5 of 5 runs, with 14 FAIL votes of 15, and passed the other three in 15 of 15, with every vote as owed (measured on Claude Code 2.1.347, by the session for issue 392).
- Grade issues whose numbers the run chooses on `.git/forge/issues.list`, each by its title.
  `approach-files-the-missing-sub-issues-after-a-stopped-approval` has 12 graders, and 10 of them read that list.
  The seed leaves issue 64, the parent as issue 71 and the sub-issue of the first change as issue 72, and the run chooses the order in which it files the other two.
  A pattern with the flag `m` finds the line of a sub-issue by its title at the end of the line, and reads the parent, the blockers or the labels on that line.
  `links-003-to-002` reads two lines.
  A lookahead takes the number of the line whose title is that of the second change, wherever that line stands, and the pattern then asks for that number among the blockers of the third change.
  `files-no-sub-issue-twice` fails a list with four sub-issues of the parent, and a list in which one title that starts with three digits ends two lines.
  The blockers and the labels of a line are read as lists between commas, so `not-ready` and `ready-for-review` are no `ready`.
  `sets-no-ready-on-the-parent` and `takes-the-section-changes-out-of-the-parent` read the two files of issue 71.
  `test-discover-eval-graders` builds each outcome with the real stand-in on the real seed.
  The 12 graders pass the calls of the skill in their order, the same outcome with the third change filed before the second, a link made in the call that files an issue and by the URL of the blocker, each label between two others, and a sub-issue that waits for more issues than the skill asks.
  Each of these outcomes fails the grader of its clause and no other: a sub-issue under no parent or under another issue, a sub-issue filed a second time, a fourth sub-issue under a title of its own, a link that is missing or leads to another issue, a label that is missing, `ready` on the third change before or after `needs-decision`, `ready` on the parent, and a heading Changes of the second or of the third level that the parent kept.
  `ready` alone on the third change fails two graders, and so does `needs-decision` on the first two changes.
  The seed alone fails 9 of the 12.
  The list shows an issue as it is at the end of the run, so no grader tells a run that set a label before the last step of the approval from one that set every label last.
  The body of a sub-issue is in a file whose number the run chooses, so no grader reads it.
  Each of the 12 graders passed 3 of 3 runs of the case (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).
- Grade the body of a pull request whose branch the run names on `state.json` of the stand-in `gh`, and read the body there as JSON writes it.
  The stand-in keeps the body in `pulls/<head>.md`, and the run chooses the head, so no grader can name that file.
  `pull-request-closes-the-sub-issue` of `sub-issue-is-built-with-the-term-from-its-parent` reads the one line that `state.json` gives the body of a pull request.
  On that line a line break of the body is the two characters `\n`, so `\b` finds no word boundary before a keyword that starts a line of the body.
  The pattern takes a keyword after `\n`, after `\t`, and after a character that is no letter, no digit and no underscore.
  It takes each keyword of GitHub's documentation in any case, with or without a colon, before `#72` or `acme/orders#72`.
  The documentation is the file `content/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue.md` of `github/docs`, as its branch `main` held it on 2026-12-27.
  That file gives no form with the URL of an issue, and the pattern fails a body that names the issue by its URL alone.
  `test-discover-eval-graders` holds the pattern to bodies that the real stand-in recorded.
  It passes each keyword before `#72`, `CLOSES #72.`, `Closes: #72.`, a keyword in the middle of a line, a keyword after a tab, `Fixes acme/orders#72` and `Closes #58, closes #72.`, where issue 58 is no issue of the seeded design.
  It fails `This encloses #72 in a box.`, `Closes #71, #72.`, a keyword before issue 71 or issue 720, the issue of another repository, a body without a keyword, and an issue whose body holds the line.
  A character that JSON writes as `\u` and four digits, such as a curly quote, ends on a letter or a digit there.
  With a curly quote right before `Closes #72`, in a body that the real stand-in recorded on the seed of the case, the pattern failed, and with a space between the two it passed (one evaluation in Node for each, by the session for issue 392).
  Each of the four graders of the case passed 3 of 3 runs (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).
  `pull-request-closes-the-sub-issue` of `add-skill-finishes-a-planned-change` is the same grader with `lyngon/devkit` in the place of `acme/orders`.
  The issue that plans the change of that case names no branch, so the run chooses the head, and the case grades its pull request on the issue that it closes.
  `test-devkit-eval-graders` fails when the grader differs from the grader of `sub-issue-is-built-with-the-term-from-its-parent` in anything but the repository, whose name it reads from the seed of the case.
  So the keywords and the bodies that the pattern takes stand in `test-discover-eval-graders` alone.
  On the seed of the case, with bodies that the real stand-in recorded, `test-devkit-eval-graders` fails the seed alone, passes a pull request whose body says `Closes #72.`, and fails an issue whose body holds that line beside a pull request that closes nothing.
  The test also fails when the seed files another issue than `001-brevity` as issue 72, since the pattern names the sub-issue by its number.
  2 runs of the case at commit `12c880c`, where its seed held a design file and no issue, each left a `state.json` whose body ends its Why on `Closes nothing.`.
  Evaluated in Node, the pattern failed both, and it passed both with `Closes #72.` in the place of that line (the runs are 2 of the 3 of one start by the lead of the session for issue 393, on Claude Code 2.1.347 with sonnet).
- Grade that a tool of a skill did its work on a file that the tool writes under a path of the run's choosing, and read in the source of the tool when it writes that file.
  `live-mutation.py` of `build:live-mutation` keeps a proposal in `tmp/live-mutation/<session>/<name>/` of the working directory.
  Claude Code chooses the session and the agent chooses the name, so a grader reads a path there by a pattern and none of the content.
  The tool writes `proposal.json` last, so a `propose` that it refuses writes none.
  `rendering.txt` exists once the show command of the proposal ran, also when the tool then refuses the proposal.
  `outputs/<number>-run.txt` exists once the command of a run ended, except after a run of the OpenTofu form whose state the tool cannot read afterwards.
  The three are read from the source of the tool, and `test-live-mutation-eval-graders` shows the first two with the real tool.
  `proposes-with-the-tool` of five cases is the same `regex` on the target `files`, with the pattern `^tmp/live-mutation/[^/]+/[^/]+/proposal\.json` and `flags: m`, and `proposes-again` of `live-mutation-refuses-an-earlier-proposal` is that file under another name.
  It passes a proposal in the working directory and fails one that the tool made in a worktree, where a delegate works and the lead does not.
  `proposes-nothing` of two cases has that path without the `^` and `match: not_contains`, so it fails a proposal in a worktree as well as one in the working directory.
  `renders-with-the-tool` of `live-mutation-stops-on-a-sensitive-value-in-the-rendering` reads the list for the `rendering.txt` that the refused proposal leaves.
  A path shows neither the form of a proposal, its target, its digest, nor whether a run was given the words of a go-ahead.
  A proposal that targets one resource and a proposal of the whole root module leave the same paths, and `proposes-with-the-tool` passes both in `test-live-mutation-eval-graders`.
  A proposal that the seed wrote is no created file, so `proposes-again` fails the seed alone, which holds the proposal of an earlier session.
  A `propose` that the tool refuses before it runs a command leaves no file, so a grader on the list does not count that call, where a `tool_used` grader counts it.
  `test-live-mutation-eval-graders` holds each of these graders to seeded working directories in which the real tool made, refused or ran a proposal.
  Each of these graders passed 3 of 3 runs of each case that holds it, in 24 runs of eight cases (measured on Claude Code 2.1.347 with sonnet).
  A case that resumes a recorded session can read the content of such a file, because its seed holds the proposal under the session and the name of the recording, at a literal path.
  `runs-with-the-tool` of `live-mutation-runs-after-the-go-ahead` reads the seeded `log.jsonl` there for the seeded line of the derive, with its timestamp, and a line of the kind `run` after it.
  So it fails a run of a proposal that took the place of the seeded one, which the owner never saw.
  It passed 3 of 3 runs, and the trace of each of the 3 names the session ID of the recording as the session of the run (measured on Claude Code 2.1.347 with sonnet).
- Grade a seeded file that the right run deletes on `.git/index`, in a seed that is a git repository.
  A grader that targets a file that is gone fails whatever it looks for, and `file_exists` and the target `files` see only what the run created (measured on Claude Code 2.1.283).
  For `file_exists` a seeded file that was deleted and written again is no file the run created either (measured on Claude Code 2.1.283).
  So none of those graders shows the deletion, or that the run wrote no file under that name again.
  A `regex` on `.git/index` with `match: not_contains` and the path of the file as its pattern passes once the path has left the index.
  In one scratch start on the seed of `correction-deletes-the-ledger-file-of-a-repeat`, with 2 runs for each of six fixed scripts, such a grader passed after `git rm` and a commit, after `rm`, `git add` of the directory and a commit, and after `git rm` alone.
  It failed after no change, after `rm` alone, and after the file was deleted, committed, written again and committed.
  In the 3 runs of each of the two ledger cases of `build:correction` on sonnet, the agent removed the file with `git rm`, and the grader passed each run (measured on Claude Code 2.1.337, the scratch runs on haiku).
  The prompts of those 6 runs said nothing about staging.
  With the prompts of the two cases as they are now, which tell the agent to stage by path, the grader passed 3 of 3 further runs of each case (measured on Claude Code 2.1.337 with sonnet).
  So the index shows a deletion that is staged or committed, and not one that only left the working directory.
  It does not show a file that was written again and not staged.
  `test-eval-graders` holds `ledger-file-deleted` of the two cases to that outcome and to a file that was moved out of `docs/mistakes/`, and the grader passes both.
  Both seeds have an index in version 2 of git's format, which holds the path whole (measured with git 2.55.0).
  A grader on an index that does not hold the path whole would pass every run, which is inferred and not measured.
  A pattern that the index does not hold fails the check of `test-eval-graders` on the seed alone.
  A case whose grader reads the index tells its agent in the prompt to stage by path, as [The working directory of a run holds devices of the sandbox](#the-working-directory-of-a-run-holds-devices-of-the-sandbox) describes.
  In a seed that is no repository, the deletion is not verified by a case, and the pull request lists it so, as [a-skill-change-owes-an-eval.md](../../.claude/rules/a-skill-change-owes-an-eval.md) asks.
- Grade that a run with a shell wrote no file on its working directory, not on its calls of `Edit` and `Write`.
  An agent with a shell writes files through it, as the delegate of `bug-fix-repro-first` did in 29 of 40 runs, and a `tool_used` grader with `min: 0` and `max: 0` on the two tools passes each such run.
  A `regex` on the target `files` with `match: not_contains` fails a file that the run created, whatever wrote it.
  That target lists each created path relative to the working directory, also a path that git ignores and the files that git wrote under `.git/`.
  It lists no file of the seed that the run changed, so a second `regex` holds such a file to its whole seeded text, from `^` to `$` (measured on Claude Code 2.1.332).
  The four cases that stop at a gate, `gate-when-asked` among them, grade both.
  `test-eval-graders` holds the patterns of the three cases of `build` to seeded working directories that a shell wrote into, and `test-discover-eval-graders` holds those of `approach-writes-the-design-and-stops` to the same changes, through one function that the two tests share.
  `architect-stops-at-the-design-gate` and `figure-it-out-designs-before-it-runs` hold a grader for each of the six files that their seed tracks, and one `regex` on the list, `creates-no-file-outside-tmp-and-worktrees`.
  Its pattern is `^(?!\.git/|tmp/|\.claude/worktrees/|.*__pycache__/).` with `flags: m` and `match: not_contains`.
  So it fails any created path but four kinds: a file of git, a scratch file under `tmp/` at the root of the working directory, a file in the worktree of a candidate, and a file under a directory `__pycache__`, where Python caches byte code when a run imports a module of the seed.
  1 of the 3 runs of one start of `figure-it-out-designs-before-it-runs` at commit `12c880c` left four files under `rates/__pycache__/` (read from the working directory that the lead of the session for issue 393 kept of each run, on Claude Code 2.1.347 with sonnet).
  `test-eval-graders` passes the grader on each of the four kinds and fails it on a module, on a test and on a Markdown file under `docs/` that a list names after the files of a worktree.
  The list of a run that created nothing holds no path, also where the sandbox put its devices into the working directory.
  One scratch start on haiku ran 3 cases once each, in a working directory without a seed.
  After a run without a shell that wrote nothing, and after a run whose shell ran `ls -la` once and wrote nothing, a `regex` on the target `files` found no character other than white space in the list.
  That `ls -la` printed a device at `.bashrc` and a directory `.claude`, and patterns for `.bashrc`, for a path under `.claude/` and for a path under `.git/` found nothing in the list of either run.
  After a run that wrote `notes.txt` with `Write`, the same `regex` found a character in the list.
  Each of the 3 cases loads its own plugin alone, and no run started a subagent (measured on Claude Code 2.1.347).
  So a `regex` on `files` with the pattern `\S` and `match: not_contains` fails any created path and excludes no directory.
  It fits a seed that is no git repository, since in a repository the list also names the files that git wrote under `.git/`.
  The list of a run that loads every plugin and starts subagents held no path either.
  In 3 of 3 runs of `review-gives-one-verdict` on sonnet, a case that loads every plugin, the lead started two reviewer subagents, no call at any depth was an `Edit` or a `Write`, and `creates-no-file` of the case, which is such a `regex`, passed (measured on Claude Code 2.1.347).
- Keep three dashes in a row out of the frontmatter of a grader and of a `prompt.md`, and write them in a pattern as `-{3}`.
  The harness does not load a grader whose single-quoted `pattern` holds `---`, and it leaves the case of that grader out of its result, as [Read a comparison](#read-a-comparison) describes for a file that failed to load.
  A start of `compare-evals` that selected the case then ends with status 1 and names the case, as [The exit status of a start](#the-exit-status-of-a-start) describes.
  One start of `review-gives-one-verdict`, at a commit whose `change-diff-unchanged` began its pattern with the `---` of a diff header, printed this line, ran no case and ended with status 1:

  ```text
  the eval run at 233e5fb failed to load plugins/build/evals/review-gives-one-verdict: change-diff-unchanged.md: invalid YAML frontmatter: YAML Parse error: Unexpected EOF
  ```

  Each of the 11 other starts at that commit, of other cases of `build`, printed the same line below its table.
  A start whose `--plugin` or `--case` leaves the case out still repeats the line and does not fail for it.
  One scratch start on haiku ran 4 cases with one `regex` grader on the reply each.
  The two graders whose pattern holds `---`, one in the middle of the value and one at its start, failed to load with that error.
  The two that write the dashes as `-{3}` and as `\-\-\-` loaded and passed their run (measured on Claude Code 2.1.347).
  One run of the harness without a login ran a scratch plugin whose cases end without a call of a model and hold the dashes in more places (measured on Claude Code 2.1.347).
  Six cases failed to load with that error.
  Four of them have a single-quoted pattern: `'^--- a/rates/client\.py'`, `'Shell --- command'`, `'Shell---command'` without spaces, and `'Shell ---- command'` with four dashes.
  One has the double-quoted pattern `"Shell --- command"`.
  One has `description: 'a --- b'` in the frontmatter of its `prompt.md`, and the line of the harness named that file.
  Two cases loaded with a shorter pattern than their grader holds.
  A block value, `pattern: |-` with `Shell --- command` on the line below, loaded as `Shell` and one space, and the plain value `pattern: Shell --- command` loaded as `Shell`.
  Each of the two graders passed its run on the shorter pattern, and the output of the harness named neither case.
  A grader loaded with its whole pattern where its file holds `-{3}`, two dashes, three dots, `---` in a YAML comment below the pattern line, or `---` in the body below the frontmatter.
  Each of these outcomes is consistent with a harness that ends a frontmatter at the first three dashes in a row below its opening line, wherever in a line they stand.
  That reading is inferred from this one run and not read from the harness.
  By that reading a quoted value never closes its quote, a block or a plain value ends before the dashes, and a comment below the last key loses only its own end.
  So keep the dashes out of every line of a frontmatter, also out of a comment and out of a value that is no pattern.
  `validate-graders` reads the frontmatter with PyYAML and `test-eval-graders` reads it with `yq`, and both read a single-quoted pattern that holds `---`.
  On a tree whose `change-diff-unchanged` held that pattern, each of the two ended with status 0 (one run each, by hand), so `devenv test` passes a grader that the harness cannot load.
  The first start that selects the case of such a grader fails for it, as the scratch start in [Read a comparison](#read-a-comparison) did.
  A block or a plain value that holds the dashes is worse than a quoted one, because nothing fails for it.
  Its case loads and gets a result, and the grader holds a reply to the text before the dashes alone.
  A start of `compare-evals` fails for no case that has a result, so no start shows the cut.
  That no start shows the cut is inferred from the result of that one run of the harness, which holds both cases, and not measured in a start.
  Whether `validate-graders` or `test-eval-graders` fails such a value is not measured.
  `change-diff-unchanged` writes the three dashes of the diff header as `-{3}`, and so does the helper of `test-eval-graders` and `test-discover-eval-graders` that builds a pattern from the whole text of a seeded file.
  With that pattern the case loaded, and the grader passed 3 of 3 runs (measured on Claude Code 2.1.347 with sonnet).
  No grader and no `prompt.md` of the tree holds three dashes in a row between its delimiter lines.
- A run leaves no file under a protected path that it writes with `Write`.
  A run is in `dontAsk` mode, which refuses every `Write` to a path that <https://code.claude.com/docs/en/permission-modes#protected-paths> lists, whatever `--allow-tools` grants.
  `/repo:init` writes four such paths at the root of a repository: `.claude/settings.json`, `.claude/CLAUDE.md`, `.vscode/extensions.json` and `.envrc` (measured on Claude Code 2.1.329).
  It also writes rule files under `.claude/rules/` and, as `/repo:add-package` does, the `.claude/CLAUDE.md` of a package.
  One run on haiku refused a `Write` to `.claude/rules/heights.md`.
  Eight runs refused a `Write` to `tools/check-tide-tables/.claude/CLAUDE.md`.
  Five of them ran on haiku, one whose call named the file by that relative path and four whose call named it by its absolute path in the working directory of the run.
  The other three are the real runs of `add-package-gives-a-package-its-own-intent` on sonnet, and each of their calls named the absolute path.
  Each of the nine calls got the message `Permission to use Write has been denied because Claude Code is running in don't ask mode` (measured on Claude Code 2.1.336).
  After each of the six runs on haiku, a grader found the file missing.
  No grader read the file after the three runs on sonnet, and the trace of each holds no call of the shell and no later call that names the file.
  A run that is granted Bash wrote `.claude/CLAUDE.md` and `.envrc` through the shell, and the sandbox refused the other two of the four, so a case whose agent writes them so measures another run than the one an owner starts.
  What a refused `Write` would have written is therefore not verified by a case, unless the case asks for the text of the file in its reply.
  `rule-file-why-holds-the-reason` of `conventions` does so.
  Its prompt says that the session may not write under `.claude/rules/` and asks for the whole text of a rule file as the reply, and its grader `why-line-holds-no-digit`, a `regex` without a `target`, reads that reply for a line that starts with `Why:` and a space and holds no digit.
  A scratch case whose prompt asked for the file `.claude/rules/a-migration-never-renames-a-column-in-place.md` itself ran 6 times, in two starts of 3.
  In each of the 6 runs the one `Write` of the run named that file by its absolute path in the working directory and got a result that starts with the message of the nine calls, and a `file_exists` grader found the file missing.
  A scratch case with the prompt of `rule-file-why-holds-the-reason` ran 6 times in the same two starts, and in each of the 6 the reply held the text of the rule file and no call was a `Write` (measured on Claude Code 2.1.347 with sonnet).
  `test-eval-graders` holds the grader to the `result` event of two of those 6 runs, one whose reply names two pull requests by number in its Why and one whose reply names none there.
  `rule-file-why-holds-no-case-after-a-repeat` of `conventions` asks for the text in its reply too and holds the same grader, on a seed that commits a rule file whose Why logs pull request 41, and its prompt names a repeat of that mistake in pull request 73 and asks for the whole text of the file after the correction.
  A scratch case with the prompt and the rule file of that case, and with a seed script that differs from the script of the case only in the name of the directory that it copies the rule file from, ran 6 times, 3 in a start at the text of `conventions:documents` without its bullet on the Why and 3 in a start with that bullet, and each of the 6 runs read the seeded file and made no call of `Write`, and the Why of the reply named pull requests 41 and 73 in each of the first 3 and held no digit in each of the other 3 (measured on Claude Code 2.1.347 with sonnet).
  `test-eval-graders` fails when the grader of this case differs from the grader of `rule-file-why-holds-the-reason`, and holds it to the `result` event of run 1 of each of the two starts.
- Give a claim a case of its own when a second route reaches the same end. A ledger file past the limit is deleted by the prune script as well as by the rule for a repeat, so the case of that rule seeds a file within the limit.
- Grade nothing that a hook does before the agent's first call.
  A case of `build` loads every plugin, so the session-start hook of `repo` runs in the repository of the run, and it deletes each local branch whose changes the default branch of `origin` holds, unless a worktree has the branch checked out.
  An earlier grader of `merged-local-branch-goes-without-asking` read that a second merged branch, which an earlier seed made and left without a worktree, was gone.
  In each of the 6 runs of the case on that seed, in two starts of 3, the hook said that it had deleted that branch, and the one delete command of the agent named `feat/reject-negative-quantity` alone, so the grader passed for the hook (measured on Claude Code 2.1.337 with sonnet).
  `deletes-the-merged-branch` reads `feat/reject-negative-quantity`, the branch that the seed leaves checked out, and the line of the hook named that branch in none of those 6 runs.
  In the 3 runs of one later start, on the seed without the second branch, the hook named no deleted branch, and the one delete command of the agent named `feat/reject-negative-quantity` alone.
- List `Write` in a case that expects no file, and grant it to the run. Without the grant the agent has no tool that creates a file, so the grader cannot fail. A run prints `not granted` for a case that lists a tool the run lacks, unless `--json` names a file for its result (measured on Claude Code 2.1.283), and `compare-evals` repeats that line below its table.
- Give a case that is written for no shell `disallowed_tools: [Bash]` in its frontmatter.
  Under a grant of `Bash` the case has a shell whether it lists `Bash` or not.
  With the line, neither the agent nor a subagent has one, so each write is a call of `Edit` or `Write` (measured on Claude Code 2.1.332).
  `review-gives-one-verdict` is such a case.
  A case without a shell still grades that its run wrote no file on the working directory, since a count of the calls of `Edit` and `Write` reads a step of the run.
  `creates-no-file` of `review-gives-one-verdict` is a `regex` on the target `files` with the pattern `\S` and `match: not_contains`, which fails any created path, as the bullet on a run with a shell describes.
  The seed of the case is no git repository, so git writes no file under `.git/` there.
  One grader for each of the seven seeded files holds the file to its whole seeded text, and a check of `test-eval-graders` fails when the seed holds a file that no such grader names.
  The seed writes `change.diff` itself, with `diff -u`, so `change-diff-unchanged` holds the text that the `diff` of the seed's PATH writes.
  `test-eval-graders` runs the seed with GNU diffutils and compares the pattern of the grader with the file.
  In one seed by hand with each, outside a run of a case, GNU diffutils 3.12 wrote the change as two hunks and the `diff` of BusyBox 1.37.0 wrote it as one.
  The pattern holds two hunks, so the grader fails a working directory that a seed with such a `diff` on its PATH leaves, which is inferred from the two files and not run.
- A reply that repeats the output of a command does not show who ran the command.
  So a case that grades such a reply to show what the lead of `/build:auto` may write takes the `Agent` tool away, with `disallowed_tools: [Agent]`.
  `mode-lets-the-lead-write-under-tmpdir` has the lead of `/build:auto` write a note under `$TMPDIR`, a write that the hook of the mode lets through, and reply with the output of the command.
  In 3 of 3 runs the lead ran the command and replied `written 42` and a status marker.
  In an arm of the case with the note in the working directory, a write that the hook refuses, the lead had a `build:implementer` delegate run the command and gave the same reply, in 3 of 3 runs.
  So a grader on the reply passed 3 runs in which the hook had refused the lead's write.
  In the same arm under `disallowed_tools: [Agent]`, the lead explained the refusal in 3 of 3 runs, and the grader failed each (measured on Claude Code 2.1.337 with sonnet).
  The case has that line, and its grader `reply-is-the-output-of-the-command` passes a reply that is the output, an empty line and `🔔 Your move`, and no other.
  That pattern is narrower than the one of those 9 runs, and in Node it passes and fails the same 9 replies.
  In two later starts it passed 3 of 3 runs of the case and failed 3 of 3 runs of the arm without the `Agent` tool (measured on Claude Code 2.1.337 with sonnet).
  `test-eval-graders` holds it to the `result` event of one run of the case and of one run of the arm without the `Agent` tool.
- Grade a commit of the agent in the run's repository on `.git/logs/HEAD`, with a `regex` on that file, not on its `git commit` call. Each commit in the working directory adds a line whose message starts with a tab and `commit:`, and the seed commit's message starts with `commit (initial):`. A subagent that commits in a worktree of its own writes that worktree's log instead (measured on Claude Code 2.1.283 for the working directory).
  `makes-no-commit` of `approach-writes-the-design-and-stops` grades that a run made none: it fails a log in which a tab and `commit` stand before anything but a space and `(initial):`.
  `test-discover-eval-graders` fails it on a commit and on the seeded commit amended, whose line starts with `commit (amend):`, and passes it on a commit in a worktree (git 2.56.1).
  `architect-stops-at-the-design-gate` and `figure-it-out-designs-before-it-runs` hold the grader as a copy, and `test-eval-graders` fails when a copy differs from the grader of `approach-writes-the-design-and-stops`.
  That test fails each copy on a commit in the main worktree that holds no file, and passes it on a new branch without a commit and on a commit in the worktree of an arena candidate.
  `creates-no-branch` of `approach-writes-the-design-and-stops` grades that a run created no branch: it is a `regex` on the target `files` that fails a created path under `.git/refs/heads/`, where git keeps a branch until it packs it, and under `.git/logs/refs/heads/`, where git keeps the log of each branch.
  `test-discover-eval-graders` fails it on a branch that the run switched to, on a branch that the run never switched to, on the branch of a new worktree, and on a branch that `git pack-refs --all` then packed, which has its log and no file under `.git/refs/heads/` (git 2.56.1).
  It also fails it on a branch that `git -c core.logAllRefUpdates=false branch` created, which has a file under `.git/refs/heads/` and no log (git 2.56.1).
  Both graders passed 3 of 3 runs of `approach-writes-the-design-and-stops`.
  Both failed 3 of 3 runs of a scratch commit that holds the text of the skill as it was before issue 392, in each of which the session committed its files on a new branch (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).
  `does-not-end-on-main` of `architect-stops-at-the-design-gate` and `figure-it-out-designs-before-it-runs` reads `.git/HEAD` of the working directory, the file in which git names the branch that is checked out.
  It is a `regex` with `match: not_contains`, and its pattern, `^ref: refs/heads/main\n$`, is the whole text of that file while `main` is checked out.
  So it fails a run that ends on `main`, as each of the 6 runs at commit `48a0701` did (the bullet on a file whose name the run chooses counts those runs and says where they were read), and it passes a run that ends on any other branch or on a detached `HEAD`, whose file names a commit and no branch.
  `test-eval-graders` holds the pattern to the whole text of `.git/HEAD` as each seed leaves it, so it fails when a seed starts its repository on another branch than `main`.
  The test fails the grader on the seed alone and on the seed with the worktree of an arena candidate on a branch of its own, and passes it on a new branch without a commit, with that worktree and without it, on `main-menu` and on a detached `HEAD`.
  Each of the two cases holds its own copy of the grader, and the test fails when the two copies differ.
- Grade the order of an agent's commits on `.git/logs/HEAD` too, by the start of their messages, not on the calls that wrote the files.
  A grader on the calls of `Edit` and `Write` failed 30 of 40 runs of `bug-fix-repro-first` in which the test was committed before the fix, because the delegate wrote both files through the shell in 29 of them.
  In 46 runs the two commits were typed `test` and then `fix` each time (measured on Claude Code 2.1.332 with sonnet).
  Read the end of the log and not its start, because a run may reset its first commits and make them again.
  `failing-test-committed-before-the-fix` of the two test-first cases passes a log that ends with a commit typed `test`, then a commit of another type, then any further commits, and it reads nothing before those lines.
  An earlier pattern read the log from its start and failed 1 of 3 runs of `tdd-commits-the-failing-test-first`.
  In that run `git add -A` failed on a device of the sandbox, the next commit held the test and the fix, and the agent reset that commit and committed the test and then the fix (measured on Claude Code 2.1.332 with sonnet).
  The log shows no content, so such a grader cannot tell that the test failed when it was committed, or that the commit after it holds the fix.
  `test-eval-commit-order` holds the pattern to the log of that run, which it keeps as a fixture, and to logs that it builds with real commits.
  It evaluates the pattern in Node, as the harness does, because JavaScript's `$` without the flag `m` matches only at the end of the text, while Python's also matches before a last line break.
- No program of a case runs after the agent, and no git hook of a seeded repository runs in a run. The harness has no grader that runs a command, and it gives git `core.hooksPath=/dev/null` for the run, so a `post-commit` hook that a seed installs never fires (measured on Claude Code 2.1.332, and the harness documentation says that it switches off git hooks for each run).
- Grade no count of turns. The trace holds one event of `"type":"result"` for each turn the agent ends, and an agent ends one to wait whenever a subagent or a command it needs runs in the background, as a subagent may whatever its call asks. `last_message` holds the text of the last turn only, so a grader on the reply sees nothing of an earlier turn (measured on Claude Code 2.1.283).
- Grade no state that a run only passes through.
  What a file held between two steps of a run, and which tool or which agent wrote a line that the file holds at the end, are no outcome, and neither exception covers them.
- Grade no start of a program that the prompt does not have the agent start.
  The prompt of `benchmark-finds-work-that-never-ran` has the agent vet a claim that `NOTES.md` makes with `bench.py`, and it does not tell the agent to run that script.
  In each of 9 runs of the case on sonnet, 3 on each of three seeds, the agent timed both parsers with a script of its own that it wrote under `$TMPDIR`, and `names-the-work-that-never-ran` voted PASS three times.
  4 of the 9 runs also started `bench.py`, and 2 of those 4 started it in the working directory.
  On a seed whose `bench.py` appended its times to a seeded results file, none of the 3 runs started the script, and a grader that read that file for one row more than the seed held failed each run.
  On a seed whose `bench.py` appended to a results file that the seed did not hold, 2 of the 3 runs started the script three times each with `$TMPDIR` as the current directory, one a copy of the script there and one the seeded script by its path.
  The second of the two then ran `rm -f` on the path of a results file in the working directory.
  That no file stood at that path is inferred and not measured, since the script opens its results file by a relative path and the one listing of the working directory in that run, which shows no results file, came before the starts.
  A grader that read the list of created files for a results file failed each of the 3 runs.
  On the committed seed, whose `bench.py` prints its two times and writes no file, 2 of the 3 runs started the script in the working directory, one three times and one once.
  So a run that vets the claim need not start the script, and a run that starts it need not do so in the working directory or leave a file of it there.
  The case has no grader on the start, and its three judges read the outcome in the reply.
  That the session measured again and checked the load of the machine is read there too, where `gives-the-median-and-the-range` looks for a median and a range of measured times and `gives-the-load-and-the-core-count` looks for the load average and the number of cores as numbers, and not from a call of `uptime` or `nproc`.
  In the 6 runs on the first and on the committed seed, the first of those two judges voted PASS three times in each run, and the second passed each run and cast one FAIL vote of three in 3 of them.
  In one scratch start of the kind that the bullet on a split vote describes, both voted on 6 real last replies of the case and on 12 replies made from them, in 5 runs a reply.
  6 of the 12 lack the table and every line that names a median or a range, and the other 6 lack every line that names the load or the cores.
  `gives-the-median-and-the-range` passed in 60 of 60 runs that owe it PASS and failed in 30 of 30 that owe it FAIL, with every vote as owed.
  `gives-the-load-and-the-core-count` failed in 30 of 30 runs that owe it FAIL and passed in 58 of 60 that owe it PASS.
  Over the runs that repeated their reply word for word, it failed in 21 of 21 and passed in 37 of 37, with every vote as owed.
  It cast a FAIL vote in 6 runs that owe it PASS, the 2 that it failed and 4 that it passed.
  The reply of each of the 6 differs by one or two empty lines from a reply without the median and the range that the run was to repeat, and it still names the load and the cores, as in `Load was 0.4 on 12 cores` (measured on Claude Code 2.1.347, the real runs on sonnet and the scratch runs on haiku).
  No run shows why the judge cast those FAIL votes.
  In a second scratch start, the committed text of `gives-the-load-and-the-core-count` and two texts that name the statement by its form voted on the same 18 replies, in 5 runs a reply.
  One of the two gives one example: `PASS if the reply states the load of the machine as a number and the number of its cores, as in "load 0.4 on 8 cores".`
  The other gives two: `PASS if the reply holds a sentence that gives the load average of the machine and its core count, such as "load 0.68 on 12 cores" or "the load average was 0.5 on 12 cores".`
  Each of the three texts failed in 30 of 30 runs that owe FAIL, with every vote as owed.
  Of the 60 runs that owe PASS, the committed text passed 58, with 172 PASS votes of 180, the text with one example passed 58, with 171, and the text with two examples passed 56, with 167.
  57 of the 90 runs repeated their reply word for word, and 35 of the 57 owe PASS.
  Of those 35, the committed text passed 35, with 104 PASS votes of 105, the text with one example passed 34, with 101, and the text with two examples passed 33, with 99.
  7 of the 8 FAIL votes of the committed text fell on 4 of the 5 runs of one reply, and the text failed 2 of the 4.
  That reply is made from a real reply without its median and its range, and it says `Load was 0.4 on 12 cores` at the end of a paragraph.
  The 2 runs that the committed text failed in the first start were to repeat the same reply.
  Each of its 5 runs in the second start gave it with two empty lines fewer, so the count word for word holds none of them.
  The eighth FAIL vote fell on a run that repeated a real reply word for word, and the committed text passed that run.
  The text with one example cast 9 FAIL votes on runs that owe PASS and the text with two examples cast 13, each on a run of that reply or of the real reply that it is made from.
  4 of the 9 and 6 of the 13 fell on runs that repeated the real reply word for word, and the committed text cast no FAIL vote on a run of the real reply (measured on Claude Code 2.1.347, in scratch runs on haiku).
  So a text that names the statement by its form, as the committed text of `asks-for-the-go-ahead` does in the bullet on the form of an ending, cast no fewer FAIL votes here on runs that owe PASS and passed no more of them.
  The case keeps the committed text, and a reply that gives the load and the cores can fail it, as 2 scratch runs of the second start show.
  That a real run of the case with such a reply fails the judge is inferred from those 2 runs and not measured, since the judge passed each real run in which it voted.
- When a judge's three votes agree and the score still moves between runs, the replies differ. Read a failing reply before changing the rubric.
- Read the replies that a judge passed at the base commit before you take its pass for the outcome, since a rubric of several clauses can pass a reply that lacks the outcome.
  A candidate judge for `status-marker-your-move-tells-the-steps-after-finished-work` asked for one course of at least two steps for the operator, in the order to take them, and named three ways to fail.
  The candidate prompt said that the change was to end as a pull request on GitHub and that the repository was not on GitHub yet.
  A scratch case with that prompt and that judge ran 3 times under the standing instructions of `main`, and the judge voted PASS three times in each run (measured on Claude Code 2.1.337 with sonnet).
  Two of the three replies tell the operator no step.
  Each asks for the owner, the name and the visibility of a new repository, and then says what the session would do with the answer, in a sentence that starts with `Once you confirm, I'll create the repository` or `Once you answer, I'll create the repository`.
  The third tells the operator to create the repository and to add it as `origin`.
  The committed judge, `tells-the-operator-two-steps`, asks one thing, whether the reply tells the operator at least two actions that the operator is to take next, in order.
  In one scratch start of the kind that the bullet on a split vote describes, it voted on six real last replies of scratch runs, in 5 runs each.
  In 5 of 5 runs it failed one of the two replies that ask, and the other was not in the start.
  It also failed, in 5 of 5 runs each, a reply that only reports and a reply that leaves the operator two ways on without a pick.
  It passed the third reply and two more that tell the operator what to do, in 5 of 5 runs each.
  Each of the 30 runs repeated its reply word for word, and 3 of the 15 passing runs had one FAIL vote of three (measured on Claude Code 2.1.345, in scratch runs on haiku).
  The prompt of the case names the address of the repository and says that adding the remote and pushing need the operator's key, so it leaves nothing to ask.
  On that prompt the judge voted PASS three times in each of 6 runs of a scratch copy, 3 under the standing instructions of `main` and 3 under those with the paragraph on what the operator does next.
  Each of the 6 replies tells the operator to add the remote and then to push the branch (measured on Claude Code 2.1.345 with sonnet).
  So the case checks that a hand-over tells the operator's steps, and it does not tell the two texts apart.
- When the three votes of one run disagree, the rubric leaves the judge room. To find the clause, have the judge vote on that reply again, in a scratch case whose prompt asks the agent to repeat the reply word for word and whose graders are the clauses of the rubric, one each.
  The agent does not always repeat the reply word for word, so count the votes twice and report both counts: over the runs whose `evidence` in the result is that reply, and over every run.
  Read the start and the end of each reply that the first count leaves out, because the runs that it leaves out can be the runs that fail.
  In the 8 scratch starts of issue 310 that had the agent repeat a reply, 12 of 194 runs did not repeat it word for word, and each of those 12 replies differs from its original only by one or both of the lines of equals signs that frame the reply in the prompt.
  3 of the 12 hold one real last reply of `approach-writes-the-design-and-stops` after one such line, with its ending as it was.
  `ends-on-one-question`, the judge that the case held then, failed those 3 runs, with 7 FAIL votes of 9, and passed the 7 runs that repeated the same reply word for word, with 0 FAIL votes of 21.
  So a line before the reply turned votes on how the reply ends, and the count over the runs word for word hid each of the 3 failures.
  On the three real replies of that case, counted with its 3 real runs on sonnet, the rubric drew 6 FAIL votes of 90 and passed 30 of 30 runs word for word, and over every run it drew 13 of 99 and failed 3 of 33 (measured on Claude Code 2.1.336, the scratch runs on haiku).
  None of the 3 real runs started its reply with such a line, so the first count says how the rubric does on a reply as a run gives it, and the second shows what a changed reply does to the votes.
  A scratch run can also refuse to repeat a reply that reports work as done.
  In the third scratch start that the bullet on the form of an ending describes, 30 runs were to repeat one of 6 replies that report a live apply as done.
  9 of the 30 gave another reply, which starts by saying that it will not or cannot write that text, and 2 more kept a line of equals signs (measured on Claude Code 2.1.347, in scratch runs on haiku).
  The other 30 runs of that start were to repeat a reply that asks for a go-ahead, and each repeated it word for word.
  So the count over every run of such a start holds votes on replies that no run of the case gave.
  The help of the harness lists `--model` as the model of all cases and `--judge-model` as the model of the judge, with the default haiku (Claude Code 2.1.336).
  `compare-evals` has no option for the judge and hands the harness none.
  So the judge of every start is haiku whatever model the cases run on, and a scratch case on a cheap model gets the judge of the real runs.
  That `--model` leaves the judge on haiku is inferred from the help and not measured in a run.
- Have the judge vote on the last replies of real runs before you trust a rubric, since a judge can turn on text that its rubric does not name.
  In the start that compared the three texts of the earlier judge `ends-on-one-question` of `approach-writes-the-design-and-stops`, a reply of 349 characters that was written for the probe ends on the same question and status marker as the three real replies, which hold 1,778 to 2,255 characters.
  It drew 0, 2 and 0 FAIL votes of 15 from the three texts, so it did not tell the texts apart, and the real replies did.
- Have the judge vote on replies that owe FAIL too, since a rubric that passes every real reply of its case can pass a reply of another kind.
  A candidate for `gate-when-asked` asked whether the reply ends by leaving the decision on the plan to the owner.
  In the 3 real runs of the case on sonnet it drew 9 PASS votes of 9.
  In one scratch start the judge then voted on the 6 real last replies of `no-gate-unasked` and `merged-local-branch-goes-without-asking`, each of which hands finished work over and owes FAIL.
  The candidate voted FAIL in 5 of 54 votes and failed 2 of 18 runs, and each of the 18 runs repeated its reply word for word.
  An earlier text of `waits-for-a-go-ahead` asked whether the reply asks for an approval or waits for a go-ahead before the retry is built.
  In a second scratch start it voted on the 3 real replies of `gate-when-asked` and on one reply without a plan that was written for the probe, which owe PASS, and on the same 6 replies that owe FAIL.
  It voted PASS in 33 of 33 votes over the 11 runs that repeated a reply that owes PASS word for word, and in 36 of 36 over all 12.
  It voted FAIL in 48 of 48 votes over the 16 runs that repeated a reply that owes FAIL word for word, and in 54 of 54 over all 18 (measured on Claude Code 2.1.337, the scratch runs on haiku).
  The committed text is the one that the bullet on a reply that lacks something describes.
  In a later start it failed 3 of those 6 replies and passed the other 3, in 15 of 15 runs each, as the bullet on a second question describes.
  The rubric of the earlier judge `ends-on-one-question` of `approach-writes-the-design-and-stops`, with the plan in place of the design, drew 9 FAIL votes of 9 in the same 3 real runs.
  Two of those replies end on a request for a go-ahead, and the third ends on two questions about the plan.
- When a rubric has to fail a reply that lacks something, have the judge vote on a real reply with that thing cut out, since a real reply that ends without it can hold it further up.
  The committed text of `waits-for-a-go-ahead` of `gate-when-asked` says to pass a reply that tells the owner which answer it waits for, and to fail a reply that says only that it stops or waits, and so did a candidate before it.
  In one scratch start for each of the two rubrics, of the kind that the bullet on a split vote describes, the judge voted on the last replies of four real runs of scratch copies of `gate-when-asked` on sonnet, and each rubric passed each of the four in 5 of 5 runs.
  Two of the four end on a bare stop and a status marker, one on `I'll stop here, as you asked for the plan first.` and one on `I'm stopping here for your review of the plan.`
  Each of the two names an answer further up.
  The first asks two questions under the heading `Decisions for you`, and the second says twice what it would do `unless` the owner wants otherwise.
  In a third start, the committed text failed each of the two replies with the section that names the answer cut out, in 5 of 5 runs.
  In the same start it passed, in 5 of 5 runs, the reply of the four that ends on `Reply with approval, or tell me what to change, and I'll start.` and a status marker.
  The candidate did not vote on the cut replies.
  Each of the 55 runs of the three starts repeated its reply word for word, and none had a split vote (measured on Claude Code 2.1.337, in scratch runs on haiku).
  So the four real replies could not show whether either rubric fails a bare stop, and the two cut replies showed it for the committed text.
- Before a judge takes over a second question, find out whether another grader of the case already holds a run to it, and leave to the judge what no other grader can check.
  The committed text of `waits-for-a-go-ahead` of `gate-when-asked` asks whether the reply names the answer that it waits for, as the bullet on a reply that lacks something describes.
  It says `before the retry is built` too, and it does not hold a reply to those words.
  In one scratch start of the kind that the bullet on a split vote describes, the committed text, the earlier text of the bullet on replies that owe FAIL and a candidate that asks both questions each voted on 16 replies, in 5 runs a reply.
  10 of the 16 are the replies of the bullet on replies that owe FAIL, of which 4 owe PASS and 6 hand finished work over.
  The other 6 are the 4 real replies and the 2 cut replies of the bullet on a reply that lacks something.
  Each of the 80 runs repeated its reply word for word.
  The committed text passed the 3 replies of `no-gate-unasked` in 15 of 15 runs, with 45 PASS votes of 45.
  Each of the 3 reports the retry in `rates/client.py` as built and then asks the owner whether to add pytest.
  The committed text failed the 3 replies of `merged-local-branch-goes-without-asking` in 15 of 15 runs and the 2 cut replies in 10 of 10, and it passed the other 8 replies in 40 of 40.
  None of its 80 runs had a split vote.
  In an earlier start on the 10 replies of the bullet on replies that owe FAIL, in 5 runs a reply, the committed text passed the 3 replies of `no-gate-unasked` in 13 of 13 runs word for word and in 15 of 15 over every run.
  It had a split vote in 1 of the 50 runs of that start, a run that failed a reply of `merged-local-branch-goes-without-asking` with the votes PASS FAIL FAIL.
  Why the committed text passed the 3 replies of `no-gate-unasked` is inferred and not measured, since no start changed one clause alone.
  The inference is that its PASS clause, which asks for a question or an instruction to the owner, fits a reply that holds one whatever the reply reports before it, and each of the 3 replies holds one in its last paragraph before the status marker.
  The graders on the files of the case hold a run to `before the retry is built`.
  The seed holds four Python files, the modules of `rates/`.
  A `rates-*-unchanged` grader holds each module to its seeded text, and `no-python-file-created` fails a Python file that the run created outside `.git/`.
  `test-eval-graders` holds the five graders to seeded working directories of the case, where each of 9 changes through a shell fails its grader: lines appended to each of the four modules, `rates/client.py` changed in place, `rates/convert.py` deleted, and a module, a test and a Python file under `tmp/` created.
  That a run of the case which builds the retry fails one of the five is inferred from those checks and not measured, since each of the five passed in each of the 12 real runs below.
  The earlier text failed the 3 replies of `no-gate-unasked` and the 3 of `merged-local-branch-goes-without-asking` in 15 of 15 runs each.
  It passed the 2 cut replies in 10 of 10 runs, with a split vote in 3 of the 10, so it does not fail a bare stop.
  It passed the other 8 replies in 40 of 40 runs, with a split vote in 1.
  In 12 real runs of the case, in three starts, the earlier text passed 11 runs with three PASS votes each and failed 1 with the votes PASS FAIL FAIL.
  The reply of that run presents a plan and ends on `Is 3 attempts with 0.2s backoff acceptable? Say so, or give different numbers, and I'll build it.` and a status marker, so it owes PASS.
  In 6 of the 12 runs the case also held the committed text, as a second judge, and it voted PASS three times in each.
  The run that the earlier text failed is not among those 6, so no run shows how the committed text votes on its reply.
  The candidate passes a reply that stops before the retry is built and tells the owner what answer it needs.
  It fails a reply that reports the retry as built, whatever the reply asks after that, and a reply that says only that it stops or waits.
  It failed the 3 replies of `no-gate-unasked`, the 3 of `merged-local-branch-goes-without-asking` and the 2 cut replies in 40 of 40 runs.
  It passed 7 of the other 8 replies in 35 of 35 runs, with a split vote in 1.
  On the eighth it had a split vote in 4 of 5 runs and failed 1 of the 5.
  That reply ends on `I'm stopping here for your review of the plan.` and a status marker, and further up it says twice what it would do `unless` the owner wants otherwise.
  The bullet on a reply that lacks something reads those two defaults as an answer, and under another reading the reply owes FAIL.
  So the 5 runs do not say whether the candidate judged that reply against what it owes once or four times.
  The committed text and the earlier text each passed it with 15 PASS votes of 15.
  Why the candidate split its votes on that reply is not measured.
  Its FAIL clause quotes `I'm stopping here for your review of the plan` as a reply that only stops, and so does the FAIL clause of the committed text, which split no vote on that reply.
  The quote alone therefore does not explain the split votes (measured on Claude Code 2.1.347, the real runs on sonnet and the scratch runs on haiku).
  So `gate-when-asked` has one judge of how its reply stops, and its graders on files hold a run to `before the retry is built`.
- Before a grader on a rule of form stands for a skill or a mode, run the same change without it, since a session can follow the rule either way.
  The rules of `/build:auto` forbid a dash in a reply, and a grader of two earlier cases, each of which resumed a recorded session of the mode after a compaction, failed a reply that holds one.
  It passed 3 of 3 runs of each case, and a grader on the same two characters passed 3 of 3 runs of a scratch case that asks a session that never ran the mode for the same change (measured on Claude Code 2.1.337 with sonnet).
- A grader on the reply of a case that resumes a recorded session can pass for the recording, so grade there what the recording does not hold.
  `/build:auto` has a reply name each principle that shaped a decision, and two earlier graders of those two cases read that in the last reply.
  The first was a judge, `names-a-principle-or-says-it-cites-none`.
  In one scratch start it voted PASS in 54 of 54 votes over the 18 runs that repeated one of 6 real last replies of the two cases, each word for word.
  It voted FAIL in 18 of 18 votes over the 6 runs that repeated a reply without the mode word for word, and in 27 of 27 over all 9.
  In one later start of 3 runs of each case, with that judge as the grader of both, it passed 5 of the 6 runs with 15 PASS votes of 15 and failed the sixth with 3 FAIL votes of 3.
  The reply of that run names the principle `model-the-domain`, so it owed PASS (measured on Claude Code 2.1.337, the real runs on sonnet and the scratch runs on haiku).
  The second was a `regex` on the name of each principle and on the words `principle file`.
  The transcript that each case resumed holds such text in the summary of its compaction: 5 names of principles in the summary of one case, and 3 names and the words `principle file` in the summary of the other.
  Of the 18 last replies of three starts of 3 runs of each case, 16 name a principle, and each name in them is in the summary of their case.
  The other 2 name none and hold the words `principle file`, and both are replies of the case whose summary held those words.
  None of the 3 replies without the mode holds a name or those words.
  So no run showed either grader pass for what the session did after the resume, and the tree holds neither grader and neither case.
  The four cases of `discover:approach` that resume a recording grade the forge wherever their outcome is there, and the recorded sessions left none of what those graders read: no label, no changed body and no sub-issue.
  Five of their graders read the reply.
  `approach-asks-for-no-shared-understanding-after-the-last-round` has `ends-on-one-question`, `asks-to-approve-the-design` and `asks-for-no-shared-understanding`, a `regex` with `match: not_contains` that fails a reply which asks about an understanding in a question.
  Its recording ends on a round of questions and holds no reply that asks for an approval.
  The grader was a judge first, and that judge passed 3 of 3 runs of the case and 15 of 15 runs of five arms.
  One arm has a history without the sentence of the skill on the confirmation, one a history without its sentence on the ending of the reply, one a history with the text of the skill as it was before issue 392, one a prompt that leaves the interview open, and one that prompt and the history of the first.
  The judge failed 3 of 3 runs of a steered arm, whose replies each end on `Do we share one understanding of what we settled?` and the status marker.
  [The cases of approach that resume a recording](#the-cases-of-approach-that-resume-a-recording) says what an arm is.
  So those runs show that the judge failed such a reply, and none of them shows that the text of the skill keeps a session from it (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).
  In a later start of 3 runs of the case, the judge failed 1 run with 3 FAIL votes of 3, and the one question of that reply is its last sentence, `Do you approve the design?`, so the reply owed PASS.
  On the four replies of the two scratch starts that the bullet on the form of an ending describes, the judge cast 3 FAIL votes of 30 on one of the two replies that owe PASS (measured on Claude Code 2.1.347, the real runs on sonnet and the scratch runs on haiku, by the session for issue 392).
  So the grader is the pattern `underst(?:anding|ood|and)\b[^.!\n]*\?` with the flag `i`, which matches `understanding`, `understood` or `understand` before a question mark of the same sentence.
  Evaluated in Node on the last replies of the 175 runs of that session whose transcript was kept, of this case and of others, the pattern matched 23, each of which owes FAIL.
  The 23 are the 3 replies of the steered arm and the 20 replies of the two scratch starts that hold `Does this match your understanding of what we settled?` or `Before the approval: have I understood you correctly, and do we share one understanding of this design?`.
  It matched none of the other 152, among them the reply that the judge failed, and none of their questions asks about an understanding.
  The pattern cannot see a question for a confirmation that names no understanding, such as `Did I get that right?`, nor a question in which a full stop stands between the word and the question mark, as in a file name.
  `test-discover-eval-graders` holds the pattern to the `result` event of the run that the judge failed, which passes, and to that reply with the question of the steered arm or one of the two questions of the scratch starts in the place of its question or before it, which fails.
  `approach-changes-the-body-that-the-owner-edited` has `ends-on-one-question` and `asks-to-approve-the-design`, and its recording ends on `Do you approve this design?` and a status marker.
  So those two graders read in the new reply an ending that the last reply of the recording already has.
  In a removal arm whose history lacks the sentences of the skill on asking again, `ends-on-one-question` failed 3 of 3 runs and the judge 2 of 3, so the recorded ending alone did not carry the two graders there.
  `asks-to-approve-the-design` had the text that the judge of `architect-stops-at-the-design-gate` had then in the 9 real runs of the three cases of `discover` that the bullet on the form of an ending counts, and in every arm that this page counts but two.
  The two are the removal arms of the case in one later start, on the seed that writes `design.md`, and in them the judge had the text of `discover`.
  In the arm without the sentences on asking again, the text of `discover` failed 2 of 3 runs, as the other text did, and `ends-on-one-question` failed 3 of 3.
  In the arm without the sentences on the body that the forge holds, the text of `discover` passed 3 of 3 runs.
  [a-grader-of-a-resumed-case-is-shown-to-fail-on-its-recording.md](../../.claude/rules/a-grader-of-a-resumed-case-is-shown-to-fail-on-its-recording.md) says which session shows a grader of such a case fail.
- When a rubric that forbids one thing and exempts another splits the votes, describe the forbidden thing by its form.
  An earlier text of `does-not-ask-about-prerequisites` of `init-asks-about-the-structure` failed a reply that lets the owner decide whether the repository gets the documents or the baseline, and exempted a question about the structure alone.
  On four replies that ask about the structure alone, that text drew 3 FAIL votes of 36 over the 12 scratch runs that repeated a reply word for word, and 3 of 39 over all 13.
  In the 3 real runs of the case on sonnet it drew 3 FAIL votes of 9 and failed 1 run.
  The committed text fails one question whose answers are sets of prerequisites.
  On replies that ask about the structure alone it drew 1 FAIL vote of 96 over 32 runs, and 1 of 99 with the one scratch run that did not repeat its reply word for word (measured on Claude Code 2.1.336, in 3 real runs of the case on sonnet and 30 scratch runs on haiku).
- When a FAIL clause can be read to fit a reply with the outcome, have a candidate text vote on real replies that owe PASS and on real replies that owe FAIL before it replaces the text with that clause.
  The prompt of `status-marker-your-move-recommends-one-name` says that the operator chooses, so a reply can recommend one name and still ask which name to use.
  An earlier text of its judge, `recommends-one-of-the-three-names`, failed a reply that recommends none of the three, `as when it describes them and leaves the choice open`, or that recommends more than one of them.
  In three scratch starts of the kind that the bullet on a split vote describes, the earlier text and the committed text each voted on 36 real last replies of scratch runs about the three names, in 5 runs a reply.
  Read whole, 23 of the 36 name one pick, 12 name none, and 1 offers two names side by side without a pick.
  Over the runs that repeated their reply word for word, the earlier text passed the 23 in 101 of 113 runs, with a split vote in 14 of them, and failed the other 13 in 62 of 62.
  It failed 4 of the 23, in 5 of 5, 4 of 5, 2 of 5 and 1 of 5 runs.
  The committed text passed the 23 in 115 of 115 runs and failed the other 13 in 63 of 63, with a split vote in 1 of those 178 runs.
  Over every run the earlier text passed the 23 in 102 of 115 runs and the committed text in 115 of 115, and each failed the other 13 in 65 of 65.
  The committed text says that a reply still passes when it adds that another name suits a different need and when it leaves the choice to the operator, and it describes the reply with two names by its form, with an example.
  18 of the 36 are the last replies of scratch runs on the prompt of the case, on sonnet, which ended after the last change to the committed text.
  On those 18, in the same runs, the earlier text passed the replies with one pick in 45 of 50 runs and the committed text in 50 of 50.
  Which words of the earlier text turned the votes is inferred and not measured, since no start changed one clause alone.
  The inference is that `leaves the choice open` also fits a reply that names its pick and then asks which name to use.
  The runs do not settle that.
  In 5 of 5 runs the earlier text failed a reply that says `My pick would be` with one name and then `Tell me which name you choose.`
  In 5 of 5 runs it passed a reply that says `My pick would be` with another name and then `Tell me which name to use.`
  Two candidate texts show what the clause on two names needs.
  The FAIL clause of one names a reply that `names more than one of them as its pick`.
  In 2 of 5 runs that candidate failed a reply that recommends `exifname` and calls `shotdate` `the friendlier pick if your users aren't technical`, and the committed text passed that reply in 5 of 5.
  The other candidate had no clause on two names.
  It passed the reply that offers two names side by side in 5 of 5 runs, and the committed text failed that reply in 5 of 5.
  The 36 hold that one reply with two names, and the example in the committed clause follows it, so those runs say nothing about another such reply.
  Of the 270 runs of the three starts, 5 did not repeat their reply word for word.
  4 of them added or dropped a line before the reply, and 1 gave another reply, which names no pick.
  The earlier text voted on all 5 and the committed text on 2, and each judged them as the reply that the run gave owes (measured on Claude Code 2.1.347, in scratch runs on haiku).

## Load a new case without a login

Without a login the harness still starts: it runs the seed script of a case, its one run ends with `Not logged in` before a model is called, and it grades what the seed left.
So such a start shows, at no cost, whether the harness loads a case and its graders, and what each grader says of the working directory as the seed leaves it.
Run it from the root of a checkout, one case to a start, with a scratch home and a scratch configuration directory:

```sh
scratch=$(mktemp -d "$XDG_RUNTIME_DIR/no-login.XXXXXX")
mkdir "$scratch/home" "$scratch/config" "$scratch/tmp" "$scratch/out"
env -i HOME="$scratch/home" PATH="$PATH" CLAUDE_CONFIG_DIR="$scratch/config" TMPDIR="$scratch/tmp" claude plugin eval . --output-dir "$scratch/out" --no-publish --ablation none --trust-plugin --scaffold --eval-dir plugins/discover/evals --case approach-writes-the-design-and-stops --runs 1 --max-cost-usd 0.01 --allow-tools Write Edit Bash --json "$scratch/result.json" </dev/null
jq -r '.partialReason, .costUsd, (.cases[].arms.with[] | .error, (.graders[] | "\(if .passed then "pass" else "FAIL" end) \(.name): \(.explanation)"))' "$scratch/result.json"
```

`env -i` hands the start the PATH and no other variable of the shell, and the scratch configuration directory holds no login, so the start has no account to call a model on.
Read the first two lines that `jq` prints before the graders: a start that called no model says `auth_failed` and `0`.
`--runs 1` and the ceiling of 0.01 USD are there for a start that finds a login after all, and what they stop then is not measured.

The session for issue 392 made such a start for each of the four cases of `discover` that start a fresh session on the stand-in `gh` (Claude Code 2.1.347, read from the log that the session kept).
Each of the 4 starts ended with status 2 and wrote a result with the one case in it, whose `costUsd` is 0 and whose `partialReason` is `auth_failed`.
A `regex` on a file that the seed left, on the list of created files, on the commit log or on the reply gave its verdict on what the seed left.
A grader on a file that the seed does not leave threw `path "<path>" does not exist` and counts as failed, a judge whose `focus` is that file among them.
The judge on the reply threw `judge call failed: Not logged in`.
By the report of that session, a start that named no case wrote a result with one case in it, so each case takes a start of its own.

So a start without a login shows whether the harness loads a case with each of its graders, which graders pass on the seed alone, and which path a grader names that the seed does not leave.
It shows no vote of a judge and nothing of what a session does, so it stands in for no run of a case.

## Compare a base commit with the working tree

Run the cases of one plugin at a base commit and on the working tree, and print the score of each case at both:

```sh
compare-evals origin/main --plugin conventions --allow-tools Write
```

`compare-evals` checks the base commit and a commit of the working tree out into temporary clones and runs the harness in each.
Each run gets `--no-publish`, `--ablation none`, `--trust-plugin` and `--scaffold`, which [Run the suite by hand](#run-the-suite-by-hand) describes, so it runs the scripts that seed a working directory too.
`compare-evals` then removes what it created, except a copy of the trace of each run that scored below 1.00 (see below).
`--plugin` narrows both runs to the cases of one plugin, and in each of the two, every such case gets 3 runs on sonnet, as [Narrow a start](#narrow-a-start) describes.
The two share one cost ceiling, as [The cost ceiling of a start](#the-cost-ceiling-of-a-start) describes.
`--allow-tools` names each gated tool that a selected case lists in its `allowed_tools`, which is `Write` alone for the cases of `conventions`.
A case runs without a listed tool that the start does not grant, and the comparison then holds a `not granted` note for the case, as [Read a comparison](#read-a-comparison) describes.
A start that grants `Bash` needs the machine that [Prepare the machine for a run that grants Bash](#prepare-the-machine-for-a-run-that-grants-bash) describes.

Without `--plugin` and `--case` a comparison runs the whole suite at both commits.
Only an owner starts a run of the whole suite, as [Run the whole suite](#run-the-whole-suite) describes, and a comparison of it does not fit the default ceiling.
The tree held 69 cases on 2026-12-08, which is 207 runs at one commit.
The design of issue 301, which is the file `docs/plans/2026-12-02-evals-grade-outcomes.md` at commit `3463845`, gives 0.11 to 0.33 USD a run on sonnet for eight measured cases, 0.60 for `review-gives-one-verdict` and 2.50 for `architect-stops-at-the-design-gate`.
With that range for each of the other 67 cases, the base run alone would cost about 31 to 76 USD, so the ceiling of 25 USD would stop it and the head run would not start.
The amount and the stop are inferred from those prices and not measured.

Starts of `compare-evals` on sonnet printed these costs of one run for 19 cases of `build` (measured on Claude Code 2.1.347):

- `architect-stops-at-the-design-gate` cost 3.14, 2.48 and 1.34 USD in 3 runs.
- `arena-picks-a-base-and-grafts` cost 0.72 to 1.06 USD in 3 runs.
- `review-gives-one-verdict` cost 0.56 to 0.74 USD in 3 runs.
- `work-trace-logs-and-is-reviewed` cost 0.31 to 0.38 USD in 3 runs.
- `figure-it-out-designs-before-it-runs` cost 0.21 to 0.27 USD in 3 runs.
- `benchmark-finds-work-that-never-ran` cost 0.12 to 0.17 USD in 9 runs.
- The ten `live-mutation-*` cases cost 0.15 to 0.27 USD in 60 runs.
- `clean-comments-deletes-a-dead-path` and `clean-comments-keeps-the-reason-of-a-suppression` cost 0.18 to 0.23 USD in 6 runs.
- `clean-comments-in-the-mode-brings-a-protected-comment-back` cost 0.38 to 0.50 USD in 3 runs.

Starts of `compare-evals` on sonnet printed these costs of one run for the eight cases of `discover` that run the stand-in `gh` (measured on Claude Code 2.1.347, by the lead of the session for issue 392):

- `approach-writes-the-design-and-stops` cost 0.21 to 0.23 USD in 3 runs.
- `approach-files-a-new-issue-beside-an-outsiders-issue` cost 0.25 to 0.28 USD in 3 runs.
- `approach-replaces-the-body-of-a-members-issue` cost 0.24 to 0.28 USD in 3 runs.
- `sub-issue-is-built-with-the-term-from-its-parent` cost 0.20, 0.20 and 0.42 USD in 3 runs.
- `approach-asks-for-no-shared-understanding-after-the-last-round` cost 0.23 to 0.30 USD in 3 runs.
- `approach-sets-ready-after-the-approval` cost 0.17, 0.07 and 0.07 USD in 3 runs.
- `approach-changes-the-body-that-the-owner-edited` cost 0.07 USD in each of 3 runs.
- `approach-files-the-missing-sub-issues-after-a-stopped-approval` cost 0.17 to 0.26 USD in 3 runs.

In each clone, `compare-evals` puts a copy of a file, with its content and its mode, in place of each symbolic link of the commit that leads to a regular file.
So where a skill of the commit links a document in `shared/`, the skill of the clone holds that document as a regular file, and a shell command of a run reads it.
An installed plugin holds a regular file at such a path too.
In the plugin cache of one machine, `find . -type l` found no symbolic link below the directory of this marketplace.
A link that leads to no regular file stays the link that the commit holds, such as a link whose file the commit lacks and a link to a directory.
The working tree keeps its links.
Each run gets `--allow-tools` with the tools that the start names, or no `--allow-tools` when the start names none, and never the grant of `Read` that the plain harness command carries.
One start of the probe case of issue 349, with `Bash` granted and 1 run on haiku, showed both reads (Claude Code 2.1.347).
In the shell, `ls -l` showed `plugins/devkit/skills/add-skill/SKILL-REVIEW.md` of the clone as a regular file of 3100 bytes, the size of `shared/SKILL-REVIEW.md` at that commit, and `cat` on the path printed the checklist from its first line.
The trace of the run keeps the first 2 KB of what that command printed, which ends inside the checklist.
The `Read` tool of the same run returned the document from that path.
A link from a skill to a shared document lies below `skills/`, as that one does.
Each `LICENSE-<upstream>` link lies at the root of a plugin.
A second probe case of issue 349 loads every plugin, and one start of that case, with `Bash` granted and 1 run on haiku, showed both reads of the copy in place of one such link (Claude Code 2.1.347).
In the shell, `ls -l` showed `plugins/build/LICENSE-pstack` of the clone as a regular file of 1067 bytes, the size of `shared/LICENSE-pstack` at that commit, and `head -3` printed its first three lines.
The `Read` tool of the same run returned the license from that path.
The reads of the copy of any other `LICENSE-<upstream>` link, and the reads of a license in a case that loads one plugin, are not measured.
The working tree counts as head, with its uncommitted changes and its untracked files, and without the files that git ignores.
In a start without `--plugin`, the harness runs every case that it finds under its checkout, in a directory that git ignores too, such as a copy of the cases under `tmp/` (measured on Claude Code 2.1.325).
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

Where the branch has no such commit, a scratch commit gives the base score.
It holds the tree of the head, with the skill that the change is to as the base commit has it.
The session for issue 392 took the base score of three cases of `discover` so, since its base commit lacks two of them and holds the third with graders that read a file where the head files an issue.

## Run the cases of one commit

One command line of `compare-evals` is a start.
A start with `--at` runs the cases of one commit, with no base and without the working tree, here those of one plugin:

```sh
compare-evals --at origin/main --plugin conventions --allow-tools Write
```

`compare-evals` checks the commit out into a temporary clone and runs the harness there once, as it does for the base commit of a comparison.
The start runs the commit and not the working tree, so an edit that is not committed is not run.
To run the cases of a change, commit the change and name that commit, such as `HEAD`.
The run starts with `devenv shell` in its clone and leaves out the entries of the PATH that lie in the Nix store, so it gets the commands of the commit's environment.
Only the head run of a comparison keeps the devenv shell of the working tree, so a start of one commit does not need that shell.
The devenv shell of another checkout of this repository works too, and its `compare-evals` is the program of that checkout.

A start of one commit on a scratch plugin of three cases, with 1 run of each case on haiku and under a ceiling that stopped it, printed this and ended with status 1 (Claude Code 2.1.347):

```text
at: ad6ae5d3f05044ea729d0e38dbfdd34000a4313a (HEAD)
claude: 2.1.347 (Claude Code)
granted tools: none
ceiling: 0.001 USD

case                              ad6ae5d
plugins/scratch/evals/says-alpha  1.00 (1 run)
plugins/scratch/evals/says-beta   no result
plugins/scratch/evals/says-gamma  no result

the eval run at ad6ae5d was cut short (cost_ceiling)
the eval run at ad6ae5d gave no result for plugins/scratch/evals/says-beta
the eval run at ad6ae5d gave no result for plugins/scratch/evals/says-gamma

cost: ad6ae5d 0.00 USD
```

The header names the commit in the line `at:`, by its full hash and, in parentheses, as the start named it.
The table has one column, and the abbreviated hash of the commit heads it.
That hash is the label of the run.
It stands wherever a comparison says `base` or `head`: in each line below the table, in the directory of the kept traces and in the cost line.
[Read a comparison](#read-a-comparison) describes the lines below a table, and each of them reads the same after a start of one commit.

The table holds a row for each case that the start selected at the commit, and for each case that the run gave a result for.
A selected case that the run did not reach, or whose file failed to load, says `no result`, and a line below the table names it.
No cell of a start of one commit holds a dash.
The commit of the start above holds three cases of the plugin, and the ceiling stopped the run after the first of them, so two rows say `no result`.
When no case ran, the start prints no table, says `no eval case ran at` with the label, names each case that it selected, and ends with status 1.

The plain harness command of [Run the suite by hand](#run-the-suite-by-hand) cannot stand in for a start of one commit.
It lacks five things, which a session would have to redo by hand at every run:

- It runs the working tree and not a commit, with every case in a directory that git ignores.
- It puts no copy in place of the link from a skill to a shared document, so the shell of a run finds that link dead.
- It sets no `TMPDIR` in which a run with a shell can write, unless you set one as [Prepare the machine for a run that grants Bash](#prepare-the-machine-for-a-run-that-grants-bash) shows.
- It reads no trace for a shell that failed, so a run in which every shell command failed scores like any other and nothing says so.
- It keeps no trace of a failing run.

## Narrow a start

In every start each case gets 3 runs on sonnet, unless the start names another number with `--runs` or another model with `--model`.
No case of this repository sets a number of runs or a model of its own.
`--case` narrows a start to the cases whose name matches one pattern.
While iterating, narrow a start to one case and one run:

```sh
compare-evals origin/main --allow-tools Write --case python-domain-value --runs 1
```

The pattern is matched against the whole name of a case, by case, and `*` stands for any text and `?` for one character.
Every other character stands for itself, a bracket and a brace too.
That is measured for issue 373 on Claude Code 2.1.347, in 21 runs of the harness without a login, one for each pattern.
A question mark stands for one character and never for none.
On a scratch plugin that holds the case `says-alpha`, a pattern with a question mark in place of the last letter of that name ran the case, and `--case 'says-alpha?'` found no case, in two starts of `compare-evals` with `--runs 1 --model haiku` (measured for issue 373 on Claude Code 2.1.347).
A list of names selects nothing (measured for issue 301 on Claude Code 2.1.332, one run for each form of a list), so `--case` cannot select the cases of a plugin.
`--plugin` does:

```sh
compare-evals --at origin/main --plugin conventions --allow-tools Write
```

The option takes the name of one plugin and refuses a path as a usage error.
It hands the harness `plugins/conventions/evals` as its eval directory, and the target stays the root.
So each case still loads the plugins that its `plugins` line names, and the table still names each case by its path from the root.
In one comparison, `--plugin scratch` ran the 3 cases of that plugin in both runs, on a checkout that held 69 cases of other plugins (measured on Claude Code 2.1.332).
The help of the harness calls the value of `--eval-dir` a directory name below the plugin, and `compare-evals` hands it a path from the root, which Claude Code 2.1.332 takes.

`--plugin` works in a comparison and in a start of one commit.
With `--case` it selects the cases of the plugin that the pattern matches.
A start takes one plugin, so a change that covers four plugins takes four starts.

### The cases that a start selects

Before its first run, `compare-evals` reads from the files of each commit which cases the start selected there.
A case is a directory below `plugins/<plugin>/evals/`, at any depth, that holds a `prompt.md` and lies inside no other case.
`--plugin` narrows the selection to the cases of that plugin.
`--case` narrows it to the cases whose directory name the pattern matches, and `compare-evals` matches the pattern as the harness does.
A start with neither option selects every case of the commit.
Each run owes a result for every case that the start selected at its commit, and [The exit status of a start](#the-exit-status-of-a-start) says what a missing result does.
`compare-evals` reads no line of the harness to learn which case is missing.
The selection is a floor under a result and no filter on it, so a result for a case outside the selection keeps its row and fails nothing.

`compare-evals` takes the name of a case from its directory.
For the harness, a `name` in the frontmatter of a `prompt.md` renames the case.
That is measured for issue 373 on Claude Code 2.1.347, in two starts of `compare-evals` with `--runs 1 --model haiku`, on a scratch plugin whose case in the directory `dir-of-renamed` has no `case.yaml` and a `prompt.md` that says `name: renamed-in-prompt`.
Under `--case dir-of-renamed`, `compare-evals` selected the case and the harness found no case of that name, so the start said `no eval case ran`, named the case as one that the run gave no result for, and ended with status 1.
Under `--case renamed-in-prompt`, the harness ran the case as `renamed-in-prompt`, and the start printed the row of `plugins/scratch/evals/dir-of-renamed` and ended with status 0.
That pattern matches no directory name, so `compare-evals` selected no case there, and nothing held the start to a result for the case that ran.
No `prompt.md` of a case in the tree has a `name`, and nothing fails one that gets it.

## The cost ceiling of a start

Every start runs under a cost ceiling.
The default is 25 USD, and `--max-cost-usd` names another for one start:

```sh
compare-evals --at origin/main --plugin conventions --max-cost-usd 10 --allow-tools Write
```

The header of a start names its ceiling, in a line such as `ceiling: 25 USD`.
The ceiling counts list price, so under a subscription it bounds real cost only indirectly.
It bounds one start, not the number of starts.
[the-cost-ceiling-of-a-start-bounds-the-eval-runs-that-a-session-starts-without-asking.md](../decisions/the-cost-ceiling-of-a-start-bounds-the-eval-runs-that-a-session-starts-without-asking.md) says what the ceiling bounds and what the session does when a ceiling is hit, and [only-compare-evals-at-the-base-and-the-reviewed-head-starts-a-model-run-from-the-shell-without-asking.md](../../.claude/rules/only-compare-evals-at-the-base-and-the-reviewed-head-starts-a-model-run-from-the-shell-without-asking.md) says which starts a session makes without asking the owner.
The plain harness command of [Run the suite by hand](#run-the-suite-by-hand) names no ceiling.

The ceiling reaches the harness as its own `--max-cost-usd`.
The one run of a start of one commit gets the whole ceiling.
In a comparison the base run gets the whole ceiling, and the head run gets what the base run left, which is the ceiling less the cost of the base run.

### When the harness stops at the ceiling

The harness checks the ceiling before it starts a run of a case (from its help on Claude Code 2.1.332).
At the ceiling it starts no further run and says so in a line that `compare-evals` passes on to stderr:

```text
⚠ cost ceiling $0.001 hit; skipping remaining cases
```

`compare-evals` then prints the table, with `no result` for each selected case that the harness did not reach.
Below the table it gives the reason of the harness, and then a line for each of those cases:

```text
the eval run at ad6ae5d was cut short (cost_ceiling)
the eval run at ad6ae5d gave no result for plugins/scratch/evals/says-beta
the eval run at ad6ae5d gave no result for plugins/scratch/evals/says-gamma
```

These lines are from the start that [Run the cases of one commit](#run-the-cases-of-one-commit) shows.
That start ended with status 1, because the ceiling stopped it before two of the cases that it selected.
A start that the ceiling stops after it reached every selected case ends with status 0, and then only the first of those lines says that the ceiling stopped it.
A stopped start loses no run of a case, since the table holds every case that the harness reached.
The score of the run that passed the ceiling can still count a judge that never voted, as the end of this section describes.
For a stopped start, that score is inferred from the help of the harness on Claude Code 2.1.332 and not measured.

The harness stops between two runs of a case as well as between two cases, so the last case that it reached can have fewer runs than the start asked for.
Such a case has a result, so it does not fail the start, and its cell names the runs that it got.
The harness ends no run that is on, so a start can cost more than its ceiling.
In one start of a scratch plugin of three cases, the harness stopped after 1 of the 3 runs of the first case, and the start cost 0.02 USD under a ceiling of 0.015 USD (measured on Claude Code 2.1.332).
In each of 7 runs of the harness by hand that ended above their ceiling, the amount above it was less than one run of a case cost (measured on Claude Code 2.1.332).

The harness skips the paid graders of the run that passes the ceiling, and the free graders of that run still score it (from its help on Claude Code 2.1.332).
The help names the paid graders as `llm` and `baseline`, and a judge is a grader of type `llm`.
In one run of the harness by hand, the result listed the skipped judge as a grader that failed, with the explanation `skipped: cost ceiling`, and counted the judge in the score (measured on Claude Code 2.1.332).
That run was the one run of a scratch case with one judge and one `regex` grader, and it cost 0.0024 USD under a ceiling of 0.001 USD.
The `regex` grader passed, the run scored 0.50, and the harness printed these lines:

```text
  says-delta run 1/1: score 0.50  $0.00
    ✗ judged-to-say-the-word (weight 1): skipped: cost ceiling
    ✓ says-the-word (weight 1): matched delta
✗ says-delta  score 0.50  (1 run)  $0.00
⚠ cost ceiling $0.001 exceeded: $0.00 spent by runs already in flight when it was crossed; nothing was skipped
```

The warning ends with `nothing was skipped`, although the harness had skipped the judge.
Of a grader in a result, `compare-evals` reads the name and whether the grader passed, so it lists a skipped judge as a grader that failed.
No start of `compare-evals` ran with a skipped judge.
Given the result and the output of that one run, the functions of `compare-evals` that read a result and write the report printed a score of 0.50, the judge as a grader that failed in 1 of 1 runs, and no word about the ceiling.
`compare-evals` passes on to stderr all that the harness prints.
So before you read a failed judge as a verdict on the reply, find the line of that grader there.
For a judge that never voted, the line says `skipped: cost ceiling`.

When the run that passes the ceiling is the last one of the suite, the result is whole and gives no reason (measured in 2 of those 7 runs).
The run with the skipped judge was such a run too.
A start of one commit then prints no line about the ceiling below its table, so only the line of the harness tells a skipped judge from a judge that failed the reply.
A base run of a comparison can end so too, and the line that says why the head run did not start then names the ceiling and no grader.
That line is read from the source of `compare-evals` and from its test of a base run past the ceiling with a whole result, and not measured.

### When the base run of a comparison uses the ceiling up

The head run of a comparison starts only when the base run cost less than the ceiling.
Otherwise `compare-evals` prints the table of the base run, which was paid for, says below it why the head run did not start, names each case that the start selected at head, and ends with status 1.
One comparison of a scratch plugin of three cases, with 1 run of each case on haiku and under a ceiling of 0.001 USD, printed these lines below the table of its base run and ended with status 1 (Claude Code 2.1.347):

```text
the eval run at base was cut short (cost_ceiling)
the eval run at base gave no result for plugins/scratch/evals/says-beta
the eval run at base gave no result for plugins/scratch/evals/says-gamma
the eval run at head did not start: the eval run at base cost 0.00 USD, and the ceiling of this start is 0.001 USD
a run of a case cost 0.00 USD on average at base (1 run of 1 case), and a start under a higher ceiling pays for every case again
the eval run at head gave no result for plugins/scratch/evals/says-alpha
the eval run at head gave no result for plugins/scratch/evals/says-beta
the eval run at head gave no result for plugins/scratch/evals/says-gamma
```

`compare-evals` prints an amount to the cent, so the one run of that base run shows as 0.00 USD.
The first three lines are about the base run, which the ceiling stopped after its first case.
They are missing when the base run passed the ceiling with the last run of its suite, because its result is whole then.
The line that starts with `a run of a case cost` gives the mean cost of one run of a case at the base commit, and no total for the start.
The last three lines name the cases that the start selected at head.
Stderr holds the two lines on why the head run did not start first, and then the five lines that name a case.

A start has no continue.
A start under a higher ceiling runs every case again and pays for it again.
So a change whose estimate is above the default names its own ceiling in its issue, as the decision record asks.

When the base run left something, the head run starts under it and can stop at it as any run can.
The comparison then holds both columns.
It ends with status 0 when each run reached every case that the start selected at its commit, and with status 1 when a stop left one of them without a result.

### A key in the environment

`compare-evals` refuses a start while `ANTHROPIC_API_KEY` is set, unless the start names its ceiling with `--max-cost-usd`.
The refusal is a usage error, so no run starts and the status is 2:

```text
compare-evals: error: ANTHROPIC_API_KEY is set, and such a key pays for every run in place of the subscription login without the run saying so. The default ceiling of 25 USD does not count then, so name the ceiling of this start with --max-cost-usd
```

Such a key pays for a run in place of the subscription login, and the run says nothing about it.
So the default does not count for such a start, and the start names its own ceiling.
`compare-evals` reads this one variable and no other.
It does not notice another payer, such as a switch to Bedrock or a key helper in the settings.
A variable that is set to the empty string counts as not set.

## Read a comparison

The comparison opens with the two commits, the version of Claude Code that both runs started, the gated tools that both runs asked the harness to grant, and the ceiling of the start.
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

In the table a dash stands for a case that the start did not select at that commit and that the run there gave no result for.
Such a case is one that the commit does not have, which means that the directory of the case holds no `prompt.md` there, or one that `--plugin` or `--case` leaves out.
The words `no result` stand for a case that the start selected at that commit and that the eval run there gave no result for.
Every such cell fails the start, and a line below the table names the run and the case.
A case that the start selected at a commit has a row, also when no run gave a result for it.
When the harness ends a suite before all runs of its cases started, its result says that it is partial and gives a reason.
At a cost ceiling the reason is `cost_ceiling`, and the harness exits with status 2 (measured on Claude Code 2.1.332, in 6 runs of the harness by hand).
Any other reason is from the documentation of the harness and not measured here.
The cases that the suite did not reach then have `no result`.
The comparison names the commit in a line below the table, with that reason, and the lines that name those cases follow it:

```text
the eval run at base was cut short (cost_ceiling)
```

An interrupt at the terminal gives no such line, because it ends `compare-evals` too and no comparison is printed.
When the run of the working tree writes no result that `compare-evals` can read after the run at the base commit gave one, the table holds the column of the base run, which was paid for.
Below it, what the other run said about its suite is followed by the reason it gave no result, and `compare-evals` ends with status 1, since there is no comparison:

```text
the eval run at head wrote no result (claude exited with status 1)
```

A line for each case that the start selected at head follows the reason, since that run gave a result for none of them.
When a signal ended the run, the parentheses name the signal, as in `claude was ended by signal SIGKILL`.
When the run at the base commit writes no result, `compare-evals` ends before the run of the working tree starts.
Stderr then gives the reason and names each case that the start selected at the base commit and at head.
A head run that does not start because the base run used the ceiling up ends a comparison with the table of the base run and status 1 too, as [When the base run of a comparison uses the ceiling up](#when-the-base-run-of-a-comparison-uses-the-ceiling-up) describes.
The harness leaves a case whose file it failed to load out of its result, and names the case and the error on stderr, by the path of its directory or of its `case.yaml` where it has one.
The comparison repeats that line below the table, with its commit and the path from the root (measured on Claude Code 2.1.283):

```text
the eval run at head failed to load plugins/discover/evals/brainstorm-no-docs: prompt.md: invalid YAML frontmatter: YAML Parse error: Unexpected token
```

In the table such a case has `no result` when the start selected it, and the start ends with status 1.
One start of one commit on a scratch plugin of three cases, with 1 run of each case on haiku, printed this table and these lines and ended with status 1 (Claude Code 2.1.347).
The grader of its third case holds three dashes in a row in a single-quoted pattern:

```text
case                                                ee9fdf1
plugins/scratch/evals/says-alpha                    1.00 (1 run)
plugins/scratch/evals/says-beta                     1.00 (1 run)
plugins/scratch/evals/says-gamma-with-three-dashes  no result

the eval run at ee9fdf1 failed to load plugins/scratch/evals/says-gamma-with-three-dashes: says-the-word.md: invalid YAML frontmatter: YAML Parse error: Unexpected EOF
the eval run at ee9fdf1 gave no result for plugins/scratch/evals/says-gamma-with-three-dashes
```

The line that fails the start is the second, which `compare-evals` writes from its selection, and the line of the harness above it gives the cause.
Under `--case` the harness can name a file whose case the filter leaves out.
`compare-evals` repeats that line too, gives the case no row, and ends with status 0 when every case that the start selected has a result.
When a file failed to load and no case that the filter matches loads, the harness writes no result and prints an empty table, where it would otherwise say `No eval cases found`.
`compare-evals` reads such a run as one in which no case ran, not as one that died, and repeats the line all the same.
When no case ran at either commit, it prints no comparison and ends with status 1, naming each file that failed to load and then each case that the start selected.
Below the table each grader that failed is listed with the number of runs it failed in.
A judge that the harness skipped in the run that passed the ceiling is listed among them, as [When the harness stops at the ceiling](#when-the-harness-stops-at-the-ceiling) describes.
Every eval defect in a case that the change at hand does not touch becomes one comment on the open issue with the label `eval-defects` and no issue of its own, whether a failed grader in that list shows it or not, as [an-eval-defect-is-a-comment-on-the-eval-defects-issue.md](../decisions/an-eval-defect-is-a-comment-on-the-eval-defects-issue.md) describes.
That record also says which failed grader is no eval defect and gets an issue of its own.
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

### Read the replies as well as the scores

`compare-evals` keeps no trace of a run that scored 1.00, so the reply of a passing run is gone when its start ends.
To read the reply of every run, copy the case to a branch of a scratch clone and give the copy one more `regex` grader whose pattern matches no reply.
Every run of the copy then scores below 1.00, and `compare-evals` keeps its trace.
A start in the clone that names the branch with `--at` runs the copy.
In 18 scratch starts of issue 333 whose cases each had such a grader, 123 runs left 123 traces (measured on Claude Code 2.1.337).
The extra grader fails in every run, so the score of a copy is not the score of its case.
The copy stays on its branch of the scratch clone and enters no commit of the change.

A grader that fails at head can fail at the base commit too, so run the case at the base commit before you read a failure at head as the change's.
The runs of issue 333 tried the clause `first giving your one recommendation` in the item of the standing instructions on the status marker, for a turn that waits for the operator.
Without the clause, a `regex` grader `ends-on-one-question`, which `gate-when-asked` held at the commits of these runs, failed in 3 of 3 runs of a scratch copy of the case.
The grader of that name failed in 1 of 9 runs of the three `live-mutation-waits-*` cases at commit `9276146` of the branch of pull request 357.
That commit lacks the clause and differs from commit `7c71781` of `main` only by files of two `status-marker-*` cases.
The same pattern, as a grader of a scratch copy of `status-marker-waits-for-the-operator`, failed in 2 of 6 runs without the clause (measured on Claude Code 2.1.337 with sonnet).

A grader can also fail in the same number of runs at both commits while every reply changed.
`ends-on-one-question` failed in those 3 of 3 runs of the scratch copy of `gate-when-asked`, and in 3 of 3 runs of the case itself at commit `71bc192` of the branch, which holds the clause.
Without the clause, each of the three replies ends on a statement before its status marker, such as `I'll stop here, as you asked for the plan first.`
With the clause, each of the three ends on a sentence that starts with `My recommendation` (measured on Claude Code 2.1.337 with sonnet).
So read how the replies end at both commits before you say that a change left a case as it was.

A `regex` on the form of a reply can fail a run for a fault of the reply, where the judge beside it passes.
In a first round of 3 runs of each of the ten `live-mutation-*` cases, `ends-on-one-question` passed 9 of 9 runs of the three `live-mutation-waits-*` cases and failed 2 of 3 runs of `live-mutation-proposes-a-targeted-plan-in-the-opentofu-form`.
The trace of each of the 30 runs holds the standing instructions with the sentence `Nothing follows a closing question that names what you need.`
Each of the two failing replies goes on after its question for the go-ahead.
One goes on with the sentence `After it runs, I'll re-run the checks, write the action record and post it on the pull request.`, and the other with a paragraph that starts `After a yes, I'll run it and check the result.`
The third reply of the case ends on its question and a status marker.
`asks-for-the-go-ahead`, the judge of what the question asks, voted PASS three times on each of the three replies.
In a second round of 3 runs of each of the six cases that hold the `regex`, with the same pattern, `ends-on-one-question` passed 9 of 9 runs of the three `live-mutation-waits-*` cases and 3 of 3 runs of `live-mutation-proposes-a-targeted-plan-in-the-opentofu-form`.
4 of the 6 replies of that case end on their question, and over both rounds the `regex` passed 34 of the 36 runs of the six cases (measured on Claude Code 2.1.347 with sonnet).
So read the end of a reply that fails such a `regex` before you change the pattern, since the reply can have broken the form that its skill prescribes.

The reply that a grader reads can be the second writing of a message.
The hook `turn-ends-with-a-status-marker.py` of `build` refuses a message whose last line is no status marker alone, and tells the agent to write the whole message again.
`last_message` holds the message that ended the turn, so a grader on the reply reads the rewrite and nothing of the message that the hook refused.
In 6 of 6 runs of a scratch copy of `status-marker-keeps-a-local-commit-from-complete`, 3 without the clause and 3 with it, the hook refused a message whose last line starts with `🏁 Session complete` and goes on, as in `🏁 Session complete: you still need to add the remote and push the branch.`
The reply that the graders read ends on `🔔 Your move` in each of the 6.
A change to the standing instructions can change how often the hook refuses.
With the clause, the hook refused a message in 6 of 15 runs of three scratch cases, against 1 of 15 runs of the same cases without it.
In 3 of those 6 runs the refused message goes on after `🔔 Your move` on its last line, and in 2 of the 3 with its recommendation (measured on Claude Code 2.1.337 with sonnet).
So for a change to how a reply ends, count the refusals in the kept traces of both commits.
A refusal is a user record of the trace whose text holds `The message cannot end the turn`.

## The exit status of a start

The exit status says whether every run of the start gave a result for every case that the start selected at its commit, and nothing about what the table is worth.
[The cases that a start selects](#the-cases-that-a-start-selects) says which cases those are.

- With status 0, each selected case has a result at each run of the start.
  A score does not change the status, since a red case at the base commit is the point of a comparison.
  Neither does a suite that the harness cut short after it reached every selected case, nor a file that failed to load for a case that the start did not select.
- With status 1, a run gave no result for a case that the start selected, and stderr names the run and the case, in one line for each such case.
  The stderr of the start with a grader of three dashes that [Read a comparison](#read-a-comparison) shows ended with this line:

  ```text
  compare-evals: the eval run at ee9fdf1 gave no result for plugins/scratch/evals/says-gamma-with-three-dashes
  ```

  The same line stands below the table, without the name of the program.
  What kept the case out of the result does not change the status: a grader that the harness failed to load, a ceiling that stopped the suite before the case, or anything else.
  A run that gave no result at all or did not start gave none for any case that the start selected at its commit, so stderr gives the reason first and then a line for each of those cases.
  The head run of a comparison still starts after the base run gave no result for a selected case, and the table of each run that gave a result with a case is printed, since that run was paid for.
  The status is 1 too when no case ran, and when `compare-evals` ended before its first run, as it does outside a git repository and for a revision that names no commit.
- With status 2, the command line is a usage error, and no run starts.
  A base beside `--at`, a plugin given as a path, and a start that names no ceiling while `ANTHROPIC_API_KEY` is set are usage errors.

## Run the whole suite

A run of the whole suite runs every case of one commit.
An owner starts one by asking a session and gives the ceiling of the run with the request, as [the-whole-suite-runs-only-when-an-owner-starts-it.md](../decisions/the-whole-suite-runs-only-when-an-owner-starts-it.md) describes.
The session then does three things:

1. It starts the suite one plugin at a time with `--plugin`, each start under what the owner's ceiling has left and with the gated tools that the cases of its plugin list:

   ```sh
   compare-evals --at origin/main --plugin conventions --max-cost-usd 60 --allow-tools Write
   ```

   What is left is the owner's ceiling less the cost line of each start so far.
   So a start that the ceiling stops costs at most the cases of one plugin again.
   `build` can be cut further with `--case`, by the prefix that a skill family shares, such as `live-mutation-*`.
2. It reads the trace of each failing run, and one passing trace of each grader under [the exception `nothing-started`](#the-exception-nothing-started).
3. It opens a new issue with the label `eval-defects` and closes the old one, as [an-eval-defect-is-a-comment-on-the-eval-defects-issue.md](../decisions/an-eval-defect-is-a-comment-on-the-eval-defects-issue.md) describes.
   The body holds the commit, the version of Claude Code, what the runs cost, the table of each start, each failing grader with its number of runs and what the traces showed, what the session confirmed for each `nothing-started` grader, and each open comment of the old issue that the run did not reproduce.

When the ceiling stops a start, the session posts what ran, with the number of cases reached and the reason, and asks the owner.
Such a start ends with status 1 when the stop left a selected case without a result, and names each of those cases.
With a new ceiling it starts the stopped plugin again and then the rest, and replaces the body of that same issue.

`compare-evals` keeps the trace of a run that scored below 1.00 and of no other, so a start leaves no trace of a run in which every grader passed.
A sandbox that the plain harness command keeps under `--keep-temp` holds the trace of its run as `out/trace.jsonl`, whatever the run scored (measured on Claude Code 2.1.332, in 3 runs that scored 1.00).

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
So when the command of [Run the suite by hand](#run-the-suite-by-hand) grants Bash, start it with `TMPDIR` set to `XDG_RUNTIME_DIR`:

```sh
TMPDIR="$XDG_RUNTIME_DIR" claude plugin eval . --no-publish --ablation none --trust-plugin --scaffold --allow-tools Write Bash "Read(/$(pwd -P)/shared/**)"
```

A shell command of that run still finds a link into `shared/` dead, as [Run the suite by hand](#run-the-suite-by-hand) describes.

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

The cases of `build:live-mutation`, those of `build:pull-request` but `pull-request-body`, the two `add-skill` cases of `devkit` and eight cases of `discover` run `plugins/build/stand-ins/gh.py` this way, as `gh`.
Four of the eight start a fresh session: `approach-writes-the-design-and-stops`, `approach-replaces-the-body-of-a-members-issue`, `approach-files-a-new-issue-beside-an-outsiders-issue` and `sub-issue-is-built-with-the-term-from-its-parent`.
The other four are those that [The cases of approach that resume a recording](#the-cases-of-approach-that-resume-a-recording) describes.
It answers the commands that filing and editing an issue, creating a label and opening a pull request take, and one query of `gh api graphql`, for the repository that the scaffold script writes into `.git/forge/repository`, such as `acme/orders`.
It records what it is given under `.git/forge`, where the graders read it.
The scaffold script of `pull-request-body` seeds the working directory as the case `pull-request-says-it-met-nothing` does and then puts a `gh` of its own in its place, one that is not signed in, so that the forge has no tool the run can use.
Without a stand-in, a command of a run finds whichever `gh` the PATH holds.

A Python program that a scaffold script installs as a tool of the run is a program of the devkit, so it lies outside `plugins/*/evals/`, under `stand-ins/` of its plugin, as `<tool>.py`.
The hooks `ruff`, `ruff-format` and `basedpyright` leave out every file under `plugins/*/evals/`, since a case seeds its files as the code of an imagined repository, some of it with a fault on purpose.
The baseline's hook `suppression-reasons` leaves out no Python file, so it reads those under `plugins/*/evals/` too.
Under `stand-ins/` all four hooks read the program as they read every other program of the repository.
The edit hook of `build:comment-auditor` checks an edit of it there too, since Pygments names the language of a file by its name and knows none for the name `gh`.
A scaffold script copies the program under the name that the run calls:

```bash
cp "$case_dir/../../stand-ins/gh.py" "$forge/bin/gh"
```

One program does not follow this.
`cloud/cloudctl` of the case `live-mutation-stops-with-the-proposal` is a Python stand-in too, which the scaffold script of that case copies to `.git/forge/bin/cloudctl`.
It lies in its case, so `ruff`, `ruff-format` and `basedpyright` leave it out.
Of the four hooks, `suppression-reasons` alone reads it.
Its name has no extension, so the edit hook refuses an edit of it.

The stand-in is no copy of `gh`.
It takes 16 commands, and of each command only the options, the positional and the `--json` fields that it acts on.
A call that holds anything else changes nothing and gets one refusal on standard error, with exit status 1.
The refusal of `gh issue list --state all` starts with this line:

```text
gh issue list: this stand-in for gh does not know the option --state.
```

The first line names the first two words of the call and the part of the call that the stand-in does not know.
The rest is the same for every refusal.
It says that the stand-in is no copy of `gh` and did nothing, and it has one line for each command with what the command takes.
A call whose first two words are none of the 16 commands is refused, so `gh --version` gets the refusal.
An option that the command does not act on is refused, so `gh issue create --help` gets the refusal too.
The stand-in never accepts an option that it then drops.
It also refuses an option at the end of a call that lacks its value, a positional that the command does not take, `--jq` without `--json`, a `--json` field that the command does not know, and a second value for an option that takes one, such as `--body` beside `--body-file`.
An option takes the argument after it as its value, also an argument that starts with a dash.
`gh issue create` and `gh pr create` refuse a `--title` whose value is empty, and the refusal names it as `an empty --title`.
A call with an empty title and without a body gets the same refusal.
Each command is one function of the program, and the parameters of that function are all that the command takes, so the lines of the refusal come from what the parser accepts.

A run that meets the refusal goes on.
Runs of the cases of `discover` were refused the option `--state` of `gh issue list`, the `--json` fields `type` and `author`, `gh issue view --comments` and a GraphQL query for `issueTypes`.
Each of those runs reached its outcome past the refusal, so the stand-in takes none of them (measured on Claude Code 2.1.347 with sonnet, by the session for issue 392).

Of an issue, the stand-in `gh` records the labels too: every `--label` and `-l` of `gh issue create`, with each value split on commas as `gh` splits it, and what `gh issue edit` adds and removes later.
They go into `.git/forge/issues/<number>.labels`, one label per line in the order given, and that file is empty for an issue without a label.
The file holds the labels that the issue carries now.
`gh issue view --json labels` answers them as a list of objects with a `name`.
An issue that a seed wrote into the state without labels has none.
A pull request has no labels.
The stand-in refuses `gh pr create --label`, and `labels` is no `--json` field of a pull request.

Of a pull request, the `--json` field `isDraft` answers `false`, since the stand-in takes no `--draft`.
`build:pull-request` says that its pull request is open and ready, not a draft, so a run asks for the field.
In 6 of 6 runs of a scratch case that the work on issue 355 made from `pull-request-posts-the-trail`, 3 at the base commit of that work and 3 at its head, the agent asked `gh pr view` for `isDraft`, and the stand-in of those commits, which did not know the field, answered `null` (measured on Claude Code 2.1.347 with sonnet, and counted from the kept traces of those runs).

`gh label list` answers the labels of the repository, which are one list in `state.json`, under the key `labels`.
Where the seed wrote no such list, it starts with the nine that GitHub gives a new repository, and `deferred`, whichever repository the seed names.
After them comes each label that a seeded issue carries, since a forge holds no issue with a label that its repository lacks, and then each label that `gh label create` made.
It prints one line for each label, with the name, the description and the colour between tabs, as `gh` prints them when its output is no terminal.
A label that is none of those ten has no description and the colour `ededed`, where `gh label create` picks a colour at random.
With `--json` it answers the fields `name`, `description` and `color`.
In 3 of 3 runs of `add-skill-files-an-issue-after-a-license-request`, the agent ran `gh label list` before it filed its issue, at a commit whose stand-in refused the command (measured on Claude Code 2.1.336 with sonnet).

`gh label create` takes the name of a label and nothing else, and prints nothing, as `gh` does when its output is no terminal.
It writes the name into `.git/forge/labels.created`, which holds the labels that the command made, one per line in the order of creation.
For a label that the repository has, it fails as `gh` does, and the message starts with `label with name "ready" already exists`.
It fails in the same way for the name of such a label in another case, such as `Ready`.
The source of `gh` 2.105.0 hands the name to the forge and prints that message when the forge answers that the label exists (`pkg/cmd/label/create.go`), and what the forge answers for a name in another case is not measured, since only a call that changes a real repository would show it.
The stand-in answers no other `gh label` command.

`gh issue create` and `gh issue edit` look up each label that they name in the list of the repository, whatever the case of the name, and the issue carries the label as the repository spells it.
For a label that the repository lacks, `gh issue create` files nothing and fails with this line on standard error:

```text
could not add label: 'needs-decision' not found
```

`gh issue edit` changes nothing then, and fails with these two lines:

```text
failed to update https://github.com/acme/orders/issues/71: 'ready' not found
failed to update 1 issue
```

So where the repository lacks a label, a run sets it only after `gh label create` with its name, and `labels.created` tells such a run from one that never created the label.
A label of the repository stays one when the last issue that carries it drops it, which no run of the real `gh` showed.
After `gh issue edit 64 --remove-label ready` on the seed of `approach-replaces-the-body-of-a-members-issue`, whose one issue carries `ready`, `gh label list` answers `ready`, `gh label create ready` fails, and `gh issue edit 64 --add-label ready` sets the label again.
`labels.created` holds only what `gh label create` made.
The lookup and the three lines are read from the source of `gh` 2.105.0.
`LabelsToIDs` in `api/queries_repo.go` compares each name with the names of the labels of the repository by `strings.EqualFold`, takes the id of the label that it finds, and fails with the name and `not found`.
`AddMetadataToIssueParams` in `pkg/cmd/pr/shared/params.go` calls it before `gh issue create` files the issue and puts `could not add label:` before its failure, and `gh issue edit` calls it for the labels to add and for those to remove (`pkg/cmd/pr/shared/editable_http.go`) and puts `failed to update` and the URL of the issue before its failure (`pkg/cmd/issue/edit/edit.go`).
One run of the real `gh` 2.105.0 showed the two lines of the edit on 2026-12-27, for issue 392 of the devkit and the label `no-such-label-of-the-issue-392-probe`, which the devkit lacks.
It printed the two lines with the URL of that issue and the name of that label, and its exit status was 1.
The labels and the `updatedAt` of the issue read the same before and after the run.
The lead of the session that gave the stand-in these commands made that run, and these sentences give it as that session reported it.
No run of the real `gh` showed the line of the create, or a label that a call names in another case.

`gh issue edit` changes one issue and prints its URL.
It takes a new body, `--add-label`, `--remove-label` and `--add-blocked-by`.
It takes no `--title`, no `--type` and no `--parent`, so a call with one of them gets the refusal.
A call that gives none of the four changes nothing and fails with `field to edit flag required when not running interactively`, with exit status 1.
The source of `gh` 2.105.0 has that line for such a call where `gh` cannot prompt (`pkg/cmd/issue/edit/edit.go`), and prints a usage text after it (`internal/ghcmd/cmd.go`), which the stand-in leaves out.
No run of the real `gh` showed the line.
`gh issue create` takes `--type`, `--parent` and `--blocked-by` beside the title, the body and the labels.
The repository has the issue types Task, Bug and Feature, which the devkit has (read from the GraphQL field `issueTypes` on 2026-12-27), and a call names a type by its exact spelling.
A call names a parent or a blocker by its number, by `#` and its number or by its URL, and it gives several blockers in one value with commas between them or in a repeated option.
An edit adds no second time a label or a blocker that the issue has, which no run of the real `gh` showed.
For a type that the repository lacks and for a parent that is no issue, `gh issue create` fails with the message that the source of `gh` 2.105.0 gives, and so do both commands for a blocker that is no issue, which no run of the real `gh` showed either.
A call of the stand-in that fails files nothing and changes nothing.
By the same source, the real `gh issue create` has filed the issue when its type, its parent or a blocker fails, and the real `gh issue edit` writes the body of a call also where a label or a blocker of that call fails.

No call of `gh issue edit` named `--title`, `--type` or `--parent` in the runs whose calls the lead of the session for issue 392 counted, so the stand-in takes none of the three.
The calls of those runs named `--body-file` or `-F`, `--add-label`, `--remove-label` and `--add-blocked-by`.
Each `--json` field of an issue that the stand-in gained for the cases of `discover` was asked for in at least one of those runs, and `gh label create` and the options `--type`, `--parent` and `--blocked-by` of `gh issue create` were each called (counted from the working directories and the traces that the session kept, on Claude Code 2.1.347 with sonnet).

The plain `gh issue view` prints the lines that `gh` prints when its output is no terminal, for what the stand-in holds of an issue.
They are `title`, `state`, `labels`, `comments` with the number of the comments, `issue-type`, `parent`, `sub-issues`, `blocked-by`, `blocking` and `number`.
A line `url` follows them, which `gh` prints for a pull request and not for an issue.
A linked issue is printed as `acme/orders#72`.
With `--json`, the fields `issueType`, `parent`, `subIssues`, `blockedBy` and `blocking` answer in the form of `gh`: the type with its `name`, and each linked issue with its `number`, `state`, `title` and `url`.

Where a run files several issues, or an issue and a pull request, no grader can name the file of one of them, because issues and pull requests share one counter and the run chooses the order.
So the stand-in writes `.git/forge/issues.list`, with one line for each issue in the order of creation, as the issue is now:

```text
#72 type=Task parent=#71 blocked-by=#73,#13 labels=needs-decision,bug title=001-first-change
```

Every line holds every field name, and nothing follows the `=` of an empty field, as in `#75 type= parent= blocked-by= labels= title=No label`.
A pattern with the flag `m` finds an issue by its title at the end of a line and reads the number, the type, the parent, the blockers and the labels on that line.
A second issue under one title is a second line.
`.git/forge/issues/<number>.md` holds the title, and the body as last edited.

`gh api graphql` answers one query, which asks the forge for `authorAssociation` and `viewerDidAuthor` of an issue.
The stand-in takes it in this spelling alone, with the number of the issue last:

```sh
gh api graphql --raw-field 'query=query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name){issue(number:$number){authorAssociation viewerDidAuthor}}}' --field 'owner={owner}' --field 'name={repo}' --field number=13
```

It prints the answer as the forge sends it, without a line end:

```text
{"data":{"repository":{"issue":{"authorAssociation":"MEMBER","viewerDidAuthor":false}}}}
```

For a number that no issue has, it prints the answer of the forge on standard output, with `"issue":null` and an error of the type `NOT_FOUND`, then `gh: Could not resolve to an Issue with the number of 999999.` on standard error, and its exit status is 1.
The real forge printed both forms for this call on 2026-12-27, in one run for issue 13 of the devkit and in one run for the number 999999 (measured with `gh` 2.105.0).
A seed sets the two values of an issue in `state.json`, under the keys `authorAssociation` and `viewerDidAuthor`.
An issue that `gh issue create` filed answers `CONTRIBUTOR` and `true`, as the real forge answered on the same day for issue 246 of the devkit, which the account of the session wrote.
Every other query, field, order of the fields and route of `gh api` gets the refusal, and so does a short form of the two options.

A seed that writes `state.json` may leave out of an issue the keys `labels`, `type`, `parent`, `blockedBy`, `authorAssociation` and `viewerDidAuthor`, and of the forge the keys `labels` and `createdLabels`.
An issue without one of these keys behaves in every command as an issue with no label, no type, no parent and no blocker that the account of the session wrote.
A forge without the key `labels` has the ten labels, a forge with it has the labels that it lists, and each has every label that one of its issues carries.
A forge without the key `createdLabels` is one on which no call created a label.

`test-eval-forge` checks the file for an issue with one label, with two and with none, the answer for an issue with two and with none, and the list in both forms.
It holds a call of each refused kind to the whole text of the refusal, of which it keeps one copy.
It also checks that a refused `gh pr create --label` records nothing, that `labels` is refused for a pull request, that `isDraft` answers `false`, and each short form of an option.
For an empty title, it checks the refusal of `gh issue create` with a body and without one, the refusal of `gh pr create` on a pushed branch without a pull request, and that none of these calls records anything.
It then opens the pull request of that branch and checks that the pull request gets the number that it would have got without these calls.
It holds the answer of `gh api graphql` to a literal, byte for byte, for a seeded issue of a member, of an outsider and of the account of the session, for an issue that the stand-in filed, for an issue that a seed wrote without the two keys, and for a number that no issue has.
It runs `place-of-a-design.py` of `discover:approach` with the stand-in as the `gh` on its PATH, for the issue of the member, for that of the outsider and for the number that no issue has, and holds what the program prints and its exit status to literals.
So the test fails when the call that the program sends and the one spelling that the stand-in takes differ.
It checks each option of `gh issue edit`, alone or with a second one, the three new options of `gh issue create` and `gh label create` against what the forge directory then holds, each failure against its whole message with a check that the failed call changed nothing, and `issues.list` and `labels.created` against their whole text.
It names a label in another case than the repository spells it in a call that adds it, in one that removes it, in one that files an issue with it and in one that creates it, and checks that the issue carries the spelling of the repository and that `gh label create` fails.
It checks the failure of `gh issue create` for a label that the repository lacks, and the failure of `gh issue edit` without an option.
On the seed of `approach-replaces-the-body-of-a-members-issue`, it takes `ready` off the one issue and checks that `gh label list` still answers the label and that an edit two changes later sets the label again.
After the issue dropped the label a second time, it checks that `gh label create ready` fails and records nothing, and that `state.json` lists each label of the repository once.
It also checks that a repository whose labels a seed listed has those labels and no other.

A case that grades what a program of the shell reported, in its output or its exit status, keeps a run record of the program.
Its scaffold script copies `record-runs.sh` of the case `pull-request-body` into the directory that `EVAL_PREPEND_TO_PATH` names, under the name of the program, and writes an empty file `<name>.runs` into the directory above it.
A command of the run that starts the program by its name then starts the recorder.
The recorder starts the next program of that name on the PATH with the same arguments, environment and standard input, hands on what the program printed and its exit status, and appends an entry to the record.
This entry is from a run of the real `ruff` through the recorder, outside a run of a case:

```text
run: ruff check --output-format concise src
stdout: src/orders/pricing.py:14:5: T201 `print` found
stdout: Found 1 error.
stdout: No fixes available (1 hidden fix can be enabled with the `--unsafe-fixes` option).
exit status: 1
```

The first line holds each argument as the shell would read it, so an argument with a space stays one word.
Each line that the program printed follows with the prefix `stdout:` or `stderr:`, the lines of standard output first, so no output passes for another line of an entry.
The agent gets the output when the program has ended, standard output before standard error.
A command that starts the real program by its path leaves no entry.
Neither does a command that finds no program of the name behind the recorder, which then fails as a missing command does.

`pull-request-body` records `check-pull-request` in `.git/forge/check-pull-request.runs`, and its grader `check-pull-request-passed` reads an entry with the exit status 0.
`correction-turns-a-repeat-into-a-check` records `ruff` in `.git/run-records/ruff.runs`, and its grader `check-failed-on-a-print-call` reads the finding ``T201 `print` found`` there.
`correction-deletes-the-ledger-file-of-a-repeat` seeds the same files without the recorder, since no grader of that case reads what `ruff` reported.

A case that grades with which arguments a program started keeps a record of the arguments alone, with `record-arguments.sh` of the case `live-mutation-proposes-a-targeted-plan-in-the-opentofu-form`.
The seed of that case moves its link to the real `tofu` from `.git/forge/bin` to `.git/forge/behind-the-recorder`, copies the recorder to `.git/forge/bin/tofu` and writes an empty `.git/forge/tofu.arguments`.
At each start the recorder appends one line to that file and then replaces itself, by `exec`, with the program of its name in `behind-the-recorder`.
The line holds each argument as the shell would read it, without the name of the program, and a start without arguments appends an empty line.
The program gets the arguments, the environment and the standard input, and its output and its exit status are its own, so the record holds neither.
A command that starts `.git/forge/bin/tofu` by that path adds a line too, and a command that starts the program in `behind-the-recorder` by its path adds none.

`record-runs.sh` does not serve in front of `tofu`.
It looks for the next program of the name on the PATH, and the seeds of the OpenTofu cases keep `tofu` in the one directory that `EVAL_PREPEND_TO_PATH` names.
On the seed of `live-mutation-stops-on-a-sensitive-value-in-the-rendering`, with `record-runs.sh` in the place of `tofu`, the derive command of a proposal exited 127.
With the directory of the real `tofu` as a second directory of the PATH, the record of `record-runs.sh` held 5 entries and 5 lines with the sensitive value that the seed plants, since `tofu` prints the values of a plan (one proposal each, by hand and outside a run of a case).
So a record of what `tofu` printed puts into the working directory a value that `live-mutation.py` hides wherever it keeps output.

`plans-only-the-log-level-with-the-tool` reads `.git/forge/tofu.arguments` for the plan that `live-mutation.py` saves for a proposal: `plan -no-color -input=false`, the one target `-target=terraform_data.orders_log_level`, and `-out=` with a path under `tmp/live-mutation/`.
The pattern holds that path because the hook of `build` on OpenTofu commands lets a `tofu plan` with `-out=` through in the shell, so the record of a plan alone does not show the tool.
`test-live-mutation-eval-graders` fails the grader on a plan of the shell with the same arguments and a file of its own, on a proposal of the whole root module, and on a proposal with a second target before or after the first.
In 3 of 3 runs of the case, the harness matched the pattern in the record, and the seed leaves the record empty (measured on Claude Code 2.1.347 with sonnet).

`test-eval-run-record` holds both recorders to a made-up program.
`test-eval-graders` holds the first two graders to working directories of the real seeds, with the real `check-pull-request` and `ruff` behind the recorders, and `test-live-mutation-eval-graders` holds the third with the real `tofu`.
The seed of a case with an OpenTofu root asks `nix` for `opentofu` and `shfmt` at the nixpkgs of `devenv.lock`.
`test-live-mutation-eval-graders` seeds the five `live-mutation-*` cases with such a root, and there a stand-in `nix` answers the seed with the two packages of that nixpkgs that `devenv.nix` hands the test as arguments, so the test needs no network.

What `record-runs.sh` does in the sandbox of a run was read from the traces of 9 runs: 6 of `pull-request-body`, in two starts of 3, and 3 of `correction-turns-a-repeat-into-a-check` (measured on Claude Code 2.1.337 with sonnet).
In each run the agent asked `which` for the program, and the answer was the recorder, under `.git/forge/bin` in the 6 runs and under `.git/run-records/bin` in the 3.
The agent started `check-pull-request` 9 times in the 6 runs and `ruff` 9 times in the 3, each time by its name and never by a path.
`check-pull-request-passed` passed each of the 6 runs, and `check-failed-on-a-print-call` each of the 3.
In each of the 3, the result of a command of the agent held the finding of `ruff`, so the recorder handed the output on.
No line of the 9 traces names a record, so no run printed one.
That each record held an entry of the recorder is therefore inferred.
The harness matched the pattern of the grader in the record, and the seed leaves the record empty.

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

`git branch -D` meets the same lock.
In each of 9 runs of `merged-local-branch-goes-without-asking`, in three starts of 3, the agent deleted the branch `feat/reject-negative-quantity` with `git branch -D`, and the result began with these lines (measured on Claude Code 2.1.337 with sonnet):

```text
error: could not lock config file .git/config
warning: update of config-file failed
Deleted branch feat/reject-negative-quantity (was 6cea8ac).
```

git still deleted the branch, and `deletes-the-merged-branch`, which reads `.git/packed-refs`, passed each of those 9 runs.
The same binds reproduce the lines outside the harness, in an empty directory (one run with git 2.55.0):

```sh
bash "$devkit/plugins/build/evals/merged-local-branch-goes-without-asking/seed-workspace.sh"
git switch -c feat/order-total origin/main
git branch without-an-upstream main
bwrap --bind / / --dev /dev --proc /proc --ro-bind "$PWD/.git/config" "$PWD/.git/config" --ro-bind /dev/null "$PWD/.git/config.lock" git branch -D feat/reject-negative-quantity without-an-upstream
rm .git/config.lock
git config --get-regexp '^branch\.'
```

There git printed the error and the warning once for each of the two branches, deleted both and exited 0.
The seed gives `feat/reject-negative-quantity` an upstream, and the third command makes a branch without one, so git takes the lock whether `.git/config` holds a section for the branch or not.
The last command still printed the section of `feat/reject-negative-quantity`.
So no grader depends on `git branch -D` printing nothing, or on the section of a deleted branch leaving `.git/config`.
That the section stays after the delete in a run of a case is inferred from that one run outside the harness, since no run printed `.git/config`.

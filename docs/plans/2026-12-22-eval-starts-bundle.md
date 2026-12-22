# Design for issues 373 and 349

Two changes to `scripts/compare-evals.py`, built as one commit and one test each.
This file is the contract for the build and leaves the tree when the work is done.

## Problem

A start of `compare-evals` learns the cases of a commit from the results of its runs alone.
A case that the eval tool drops, such as one whose grader fails to load, has no row in a start of one commit, and the start ends with status 0 (issue 373).
The owner decided on 2026-12-22 that the start checks this from the cases that it selected and reads no message of the eval tool for it.
So the program needs a fact that it never held: the cases that the start selected at each commit.

The checkout of a run holds each shared document as a symbolic link out of its plugin.
The sandbox of a run's shell allows reads of the loaded plugins and denies the directory that holds them, so `shared/` is absent there and `cat` on the link says `No such file or directory` (issue 349).
No option of the eval tool and no form of `--allow-tools` reaches the lists of that sandbox.
An installed plugin holds a regular file in place of each link.

Constraints: one file, standard library only, the table of a paid run still prints, and the stub of the test prints canned lines that a real run printed.

## Usage (caller's view)

No option is new.
A start of one commit in which one of three selected cases fails to load prints this on stdout, below its header, and ends with status 1:

```text
case                                                ee9fdf1
plugins/scratch/evals/says-alpha                    1.00 (1 run)
plugins/scratch/evals/says-beta                     1.00 (1 run)
plugins/scratch/evals/says-gamma-with-three-dashes  no result

the eval run at ee9fdf1 failed to load plugins/scratch/evals/says-gamma-with-three-dashes: says-the-word.md: invalid YAML frontmatter: YAML Parse error: Unexpected EOF
the eval run at ee9fdf1 gave no result for plugins/scratch/evals/says-gamma-with-three-dashes

cost: ee9fdf1 0.00 USD
```

Stderr ends with the same line behind the name of the program:

```text
compare-evals: the eval run at ee9fdf1 gave no result for plugins/scratch/evals/says-gamma-with-three-dashes
```

One rule covers every start.
The status is 0 exactly when every case that the start selected has a result at every run of the start.
Each selected case without a result is named in one line, below the table when there is a table, and on stderr.

| Start | Table | Lines below the table | Stderr, after the progress | Status |
| --- | --- | --- | --- | --- |
| Every selected case has a result | as today | as today | as today | 0 |
| One commit, a selected case without a result | a row for each selected case and each case of the result, `no result` in the cell | what the tool said, then one `gave no result for` line for each such case | `compare-evals:` and the same lines | 1 |
| Comparison, a selected case without a result at one commit | both runs ran, the rows are the union over both commits, `no result` in that column, a dash where the start selected no such case | the lines of base, then those of head | the same lines, base first | 1 |
| `--plugin NAME` | the selection at each commit is the cases below `plugins/NAME/evals/` | as above | as above | 1 only for such a case |
| `--case GLOB` | the selection is the cases whose directory name the pattern matches, and a result for another case keeps its row | a `failed to load` line for a case outside the selection is repeated as today | nothing for a case outside the selection | 0 when every selected case has a result |
| A suite cut short | `no result` for each selected case that the suite did not reach | `was cut short (<reason>)`, then one line for each such case | those lines | 1, where it is 0 today |
| No case ran, selection not empty | none, as today | none | `no eval case ran at ...`, what each run said, then one line for each selected case | 1 |
| No case ran, selection empty | none | none | as today | 1 |
| A run wrote no result or did not start | the columns of the runs that gave one, as today | as today, then one line for each selected case of each run without a column | the reason first, as today, then every `gave no result for` line of the start | 1 |

For issue 349 the caller is a shell command of a run:

```sh
cat "$checkout/plugins/devkit/skills/add-skill/SKILL-REVIEW.md"
```

In the checkout of a run that path is a regular file with the content of `shared/SKILL-REVIEW.md`, so the command prints the checklist.

## Shape

### Issue 373

- `Selector(plugin, pattern)` is the one value behind `--plugin` and `--case`, made in `parse_arguments`. Its `words()` gives `--eval-dir plugins/<plugin>/evals` and `--case <pattern>` for the eval tool, and its `selects(case)` gives the program's own answer. Both derive from the same two fields, so they cannot name different filters. `Options.eval_options` keeps `--runs` and `--model` alone.
- `Suite(held, selected)` is what the program reads of a commit. `held` is every directory with a `prompt.md`. `selected` is the cases among them that the selector takes. Only the pure `suite_of(files, selector)` makes one, from the file list that `files_of(root, commit)` reads with one `git ls-tree -r -z --name-only`.
- A case is what both validators take as one: a directory below `plugins/<plugin>/evals/`, at any depth, that holds a `prompt.md`, and nothing inside a case is a case.
- The name of a case is the last component of its directory. `name_matches(pattern, name)` matches the whole name, by case, with `*` for any run of characters and `?` for one, and every other character for itself. It is no `fnmatch`, which reads `[ab]` as a set where the eval tool reads it as text.
- `SuiteRun` carries its `Suite` in place of its commit hash, read before the clone and before any run.
- `Column(label, result, selected)` replaces `Column(label, result, present)`. A cell is a score for a case of the result, `no result` for a selected case without one, and a dash for every other name.
- The selection is a floor under the results and never a filter on them. A result for a case outside the selection keeps its row and fails nothing. A run still starts where the selection is empty.
- The selected cases without a result are one set difference, `selected` minus the names of the result. The line `the eval run at <label> gave no result for <case>` is formatted in one place and used below the table and on stderr.
- Every run of the start is held to its selection, also one that wrote no result or did not start. Its result counts as empty.
- `Printed.error` is set exactly when a stop reason or such a line exists, and `print_start` keeps its code.
- The check that a result names a case of its commit becomes set membership in `held`.
- The line about a suite cut short loses `: the table may lack cases`, since each selected case now has a row.

Deleted: `commit_has_case`, `Column.present`, `SuiteRun.commit`, `cases_of_plugin` in favour of a type that returns the plugin name, and the pairs of run and result where a column serves.

### Issue 349

- `clone_of` keeps its signature and its callers. After the checkout it puts a copy of its file, content and mode, in place of each symbolic link of the commit that leads to a regular file.
- The links are the entries of mode 120000 in the index of the checkout.
- A link that leads to no regular file stays a link, with no line and no failure. That covers a link whose file an old commit lacks and a link to a directory.
- `shared_documents` and its grant are deleted. `--allow-tools` reaches the eval tool only when the operator named a tool, and stays last.
- The hand command of the page runs the working tree and keeps its links and its grant. The page says that the shell of such a run finds a link into `shared/` dead.

### The tests

Each issue gets one block in `scripts/tests/compare-evals.sh`.

- Issue 373. A fixture commit holds three cases of one plugin, a case of a second plugin, a `prompt.md` inside the workspace of a case, and a `prompt.md` below `plugins/<plugin>/` outside `evals/`. The canned result lacks one selected case, with the `failed to load` line copied from `tmp/eval-starts-bundle/logs/373-base-three-cases.err`. Checks cover the whole output and the status of a start of one commit, a comparison in each direction, and one start for each clause of the selection, where removing the clause flips the status.
- Issue 349. A fixture holds a shared document, a link to it from a skill directory, a link whose file only the next commit adds, and a link to a directory. The stub logs what the checkout holds at the paths that a fixture file names. Checks cover both checkouts of a comparison, the working tree's own link, and that no call holds a grant that the operator did not name.

## Synthesis decision

Two candidates ran on fable with one prompt, and a judge on fable scored them without the lead's scores.
The candidates agreed on issue 373 in every part named above.
They differed on issue 349: a copy on disk after the checkout, against a derived commit that holds the file's entry at the link's path.
The lead and the judge both picked the copy on disk as the base, for the smaller boundary.

Grafted from the other candidate: the deletion of `SuiteRun.commit`, the `--case` checks that can each fail for their clause, the fixture link that resolves at head only, the stop reason first on stderr, and the sentence for the hand command.
Cut from the base: a clause that refused a link whose file lies outside the checkout, a temporary name for the copy, and `re.DOTALL`.
Rejected: the derived commit, which writes objects into the operator's repository at every start against failures that no run showed.
Decided by the lead against both candidates: a run that gave no result at all still names each of its selected cases.
Decided by the lead against the judge: the words `: the table may lack cases` go.

## Tradeoffs accepted

- We accept a third statement of what a case is, beside the two validators, in exchange for a failure that depends on no word of the eval tool.
- We accept a matcher of the program's own for `--case` in exchange for a selection that is known before the run.
- We accept that a dash now means that the start selected no such case at the commit in exchange for one meaning of `no result`: every such cell fails the start.
- We accept one line for each case without a result, which is long after a run that died, in exchange for a line that names each case and that `grep -c` counts.
- We accept that the checkout of a run differs from its commit by a type change for each replaced link in exchange for a replacement of a few file operations.
- We accept the edits of every check that pins `--allow-tools` in exchange for dropping a grant that reached no list of the sandbox and now matches no read.

## Alternatives considered

- Read the `failed to load` lines of the eval tool. The owner ruled it out, and a real start printed such a line for a case that it had not selected.
- Keep `present` and add the selection beside it. Two sets would give `no result` two meanings, one of which fails the start.
- A derived commit for issue 349. It keeps the checkout clean and resolves links without a disk, at the price of six new names and a HEAD that the header does not name.
- List `shared` as a plugin in each case. It edits 66 case files and rests on the eval tool taking a directory without a manifest as a plugin.

## Open questions and risks

- Is a question mark in `--case` exactly one character for the eval tool? One pattern showed that it matches one. A start at the fixed head settles whether it matches none.
- Does `Read` return a copied document without the grant on Claude Code 2.1.347? A start of the probe case at the fixed head shows `cat` and `Read`.
- A `prompt.md` that names itself in its frontmatter would be matched by another name than its directory. No file of the tree does, and no check refuses it.
- A base commit from before `44142a0` runs every git hook over its checkout when its shell starts. What such a hook does with a copy in place of a link is not measured.

## Next implementation step

Write the block for issue 373 in the test, see it fail on the unchanged program, then build `Selector`, `suite_of` and `Column.selected` against it.

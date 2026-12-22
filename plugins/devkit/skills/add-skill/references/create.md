# Creating a new in-house skill

Input: the design settled in the interview of `discover:interview` (name, concern, for development or for anywhere, does and does not, invocation mode, inputs and outputs, a must-trigger prompt and a must-not-trigger prompt).

## Engine

If the `skill-creator` plugin is installed (the Skill tool lists `skill-creator:skill-creator`), invoke it with the settled design as the brief and let it write the first draft.
Run neither `quick_validate.py` nor `package_skill.py` of the plugin, because the devkit uses neither.
`quick_validate.py` fails a `SKILL.md` whose frontmatter holds a key that the script does not list, and `disable-model-invocation`, which the house shape below asks for, is such a key.
`package_skill.py` runs `quick_validate.py` before it packages.
The devkit's own validators, `validate-marketplace` and `validate-shipped-text`, check the skill, and `devenv test` runs both.
If the plugin is not installed, write the skill from the house shape below.

Either way the result must satisfy the house shape before it is done.

## House shape

```text
plugins/<concern>/skills/<name>/
  SKILL.md              frontmatter on line 1; name equals the directory; description says what and when
  references/*.md       anything longer than a screen, linked by relative path
```

`SKILL.md` sections: a one-paragraph overview, "When to use", "When not to use", the workflow as numbered steps, and links to references.
`disable-model-invocation: true` for skills that write many files or ask many questions; model-invocable only when the trigger is unambiguous.
No dashes, one sentence per line.
What the skill says about the structure goes under a `With the Lyngon structure` heading, the one conditional heading, unless the plugin is `repo` or `devkit`; `validate-shipped-text` checks it.

## Evals

Create at least one case under `plugins/<concern>/evals/<case>/`: a `prompt.md` with the must-trigger prompt and one grader that reads an outcome of the skill, such as a file that the run left or the last reply of the run.
`.claude/rules/a-grader-reads-what-the-run-left.md` says what a grader may read, and the section "Grade what the run left" of `docs/conventions/evals.md` names the grader that reads each kind of outcome.
Score the case as the skill's step "Finish the change" says.
Report the result faithfully; a failing eval is a finding, not a reason to delete the case.

## Bookkeeping

- Update the plugin's README.
- New concern plugin: same files as in `install.md`.
- A member of `all` declares no `dependencies`: its skills name the skills of other members as `<plugin>:<skill>`, and `validate-shipped-text` fails a name that no skill has.
- Run `devenv test`.
- Commit as one commit on the feature branch, `feat(<concern>): add <name> skill`.

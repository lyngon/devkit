# Comment audit: when it runs

The design for [comment-audit-when-it-runs: decide whether build:clean-comments runs before every pull request](https://github.com/lyngon/devkit/issues/304), settled with the owner in an interview on 2026-12-08.
The change that finishes the work removes this file.

## Goal

The owner has decided, on numbers, when `build:clean-comments` runs and who may write a comment after it.
The audit keeps running before every pull request.
A change no longer ships a comment that its own audit showed to be false.

## Done means

- The decision record [the comment audit runs before every pull request](../decisions/the-comment-audit-runs-before-every-pull-request.md) is on `main`.
- `build:clean-comments` lets a comment that the auditor kept be corrected where the report or a later fix shows that it says something false, and still brings a deleted comment back only through the rerun of a rejected report.
- The vetting step of `build:clean-comments` judges a kept comment by the auditor's list of exceptions and states no list of its own.
- An eval case fails a run that hands over a kept comment that a fix of the run made false.
- `catalog/vendored/pstack.md` lists the changed sentences under the local patches of `plugins/build/skills/clean-comments`.
- Issue #232 carries a comment that says that the owner confirmed the reason beside every suppression on 2026-12-08.
- The pull request closes issue #304 and issue #235.

## What the owner settled

- `when-the-audit-runs`: before every pull request, as today. Two minutes for each pull request and a larger diff are worth the cleaner code. A diff without a code file gets no exemption.
- `comment-after-the-audit`: a deleted comment comes back only through a rerun, nobody writes a new comment, and a kept comment may be corrected so that it is true.
- `suppression-reasons`: `conventions:python` keeps the reason beside every suppression, and the auditor keeps its exception for that reason. A lint can hold "always a reason", and issue #232 asks for that lint.
- `design-scope`: issue #235 is settled by this change, and issue #232 stays a change of its own.

The findings of the decision review that the issue lists end as follows.

| Finding | Result |
| --- | --- |
| `p1-079` and `p2-219`, the audit before every pull request | Kept, and recorded as a decision. `build:review` stays on request. |
| `pr-218-001` and `pr-218-002`, no write after the audit | Kept for a deleted comment and a new comment, lifted for the correction of a kept comment. |
| `pr-241-001`, the reason beside a kept suppression | Kept. |
| `p1-077`, the auditor is upstream's without the persona | Kept. Of what the finding left open, issue #235 is settled here. |

## Alternatives compared

### When the audit runs

The census below decided this.
An audit on request only, as `build:review` runs, would save 122 seconds at the median for each pull request.
It would lose most of the flags, since the writer of a change cannot tell which change hides one, and 59 of 126 audits raised a flag.
It would also remove none of the audit's machinery, because the hook and the delegation rule guard the audits that do run.

An exemption for a diff without a code file would have skipped 18 of 126 audits, all of which found nothing.
An audit that finds nothing took 26 seconds at the median.
The exemption would add a sentence that takes judgment and an eval case to hold it, for that saving.

### Who writes a comment after the audit

Upstream lets the lead restore by hand.
Of the 87 audits before pull request #218 merged, leads put back part of the deletions in 7, and in 2 sessions the next audit deleted the restored comment again.

Today's text bars every write.
Of the 39 audits since, 1 report was rejected and rerun, which took 7.6 minutes and 2.58 million tokens.
The bar also produced issue #234: the audit of pull request #233 showed two docstrings to be false, and the change shipped them as they were.
It contradicts the skill's own step "Fix at the root" as well, which changes code that a kept doc comment may describe.

The chosen line keeps the rerun, which is rare and keeps the words of a restored comment with an auditor, as issue #178 asked.
It lifts the bar only where the auditor already decided that the comment stays and only a fact in it is wrong.

### How issue #235 is proven

Issue #235 asks for an eval case in which the auditor keeps a comment that only its list protects and the lead keeps that comment too.
No run has shown a lead delete such a comment: in 15 runs of `clean-comments-keeps-the-reason-of-a-suppression` none did.
A new case would pass at the base commit and at head, and prove nothing.
So the change removes the second list from the vetting step, and the proof is the score of that existing case at both commits.

## Components

### `build:clean-comments`

The paragraph after "Defer to the auditor's fresh perspective." becomes:

```md
Once the auditor has run, neither you nor a delegate brings a deleted comment back or writes a new one.
When the auditor deleted a comment that an exception protects, reject its report, and the rerun that "Vet its report" asks for brings the comment back.
A comment that the auditor kept stays true.
When its report or a later fix shows that the comment says something false, correct that statement, change nothing else of the comment, and name each correction in your reply.
```

The sentence "Every comment that the scope keeps has passed an audit since its last edit." goes, because a corrected comment has not.

In "Vet its report", the sentence on a keep becomes:

```md
A keep survives only with proof that an exception of the auditor's list protects it.
```

The list of exceptions then lives in `plugins/build/agents/comment-auditor.md` alone.
A keep that no exception protects is still deleted, and a keep that an exception protects and that states something false is corrected.

"Who makes the changes" names the correction beside each fix and each encoding, so that under `/build:auto` a `build:implementer` delegate makes it.
"Report" names the corrections.

### The eval case

`clean-comments-corrects-a-kept-comment-that-a-fix-made-false` seeds a change in which a doc comment of a public function is true, and in which the root fix of a flagged workaround makes one statement of that comment false.
Its graders read the file that the run left: the false statement is gone, the doc comment is still there, and the workaround is gone.
They read no call and no trace.

The case `clean-comments-in-the-mode-restores-only-through-a-rerun` stays as it is and holds the half of the rule that does not change.

### The provenance record

`catalog/vendored/pstack.md` describes the new sentences under the local patches of `plugins/build/skills/clean-comments`, with the census numbers and issue #234 as the reason, and the scores of the eval case.

### What outlives this file

The decision record holds when the audit runs.
The skill's text, its eval cases and the provenance record hold the rule on writes after the audit.
The eval case `clean-comments-keeps-the-reason-of-a-suppression` holds the auditor's exception for a suppression's reason.

## Measured for this design

The census read the session transcripts under `~/.claude/projects` on 2026-12-06 and spent no money.
Its script, its tables and the report of each audit are in `tmp/comment-audit-census/` of this worktree, and the script reran to the same aggregates.
They are not posted, because this repository is public and the tables quote sessions of two private repositories.

```sh
python3 -I tmp/comment-audit-census/census.py
```

| Question | Finding | Counted by |
| --- | --- | --- |
| How many audits | 126 in real sessions, 2026-10-31 to 2026-12-01, on 110 branches of 3 repositories. 28 more ran in scratch repositories and are left out. | script |
| Audits that found nothing | 42 of 126 deleted no comment and raised no flag. | script, 3 rows by hand |
| Deletions | 496 in 84 audits: 1 to 3 in 38 audits, 4 to 10 in 35, more than 10 in 11. | script, 3 rows by hand |
| Flags | 127 `MUST KILL` flags in 59 of 126 audits. | script, 26 audits by reading the report's section |
| What became of a flag | Of the 77 flags in the 40 most recent audits with a flag: 68 fixed in code, 4 reported open, 1 rejected, 4 not clear. | reading of each session |
| What a flag is | In a random 16 of the classified flags, most are a rename, a named constant, an extraction or a test for a claim, and 2 are a bug or a filed issue. | reading |
| A diff without a code file | 18 of 126 audits, and none found anything. | script |
| Duration | Median 122 s, range 9 s to 1,774 s. An audit that found nothing: median 26 s. | script, 126 of 126 |
| Tokens | Median 577,720 for each audit, of which cache reads 495,724. | script, 126 of 126 |
| Restores by hand before pull request #218 | Part of the deletions put back in 7 of 87 audits. In 2 sessions the next audit deleted the restored comment again. | keyword scan, then reading |
| Reruns since pull request #218 | 1 rejected report and rerun in 39 audits. | keyword scan, then reading |

## Proof owed

- `devenv test` passes on the pushed head.
- The new eval case and the six existing `clean-comments` cases run at the base commit and at head, 3 runs a side on sonnet. The pull request gives the score of each case at both commits and what the runs cost, and each claim about a run rests on output read from that run, as the rule `a-claim-about-runs-counts-its-runs` asks.
- The new case scores below 1.00 at the base commit, or the pull request says that it tells the two texts apart in no run and lists it as not verified.
- The estimate for the comparison is 5 to 12 USD at list price: the design of issue #301 estimated one pass over the six cases at 2 to 5 USD, and this is two passes and one more case. The building session asks the owner before it starts the runs.

## Not measured

- Whether any of the 496 deletions was wrong, beyond those that a lead named.
- What an audit costs in money. The decision review gives 0.33 to 0.40 USD for each auditor run.
- What the owner's review would have caught without the audit.
- Whether a lead at the base text leaves the false statement in the seeded doc comment, deletes it or corrects it against the rule.
- Whether the auditor keeps the seeded doc comment in every run. In the case of pull request #218 a real auditor trimmed a mixed comment itself, so that case quotes a report in its prompt.

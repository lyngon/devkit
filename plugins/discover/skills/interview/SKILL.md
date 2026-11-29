---
name: interview
description: Interview the user relentlessly about a plan, decision, or idea. Use when the user wants to stress-test their thinking, asks to be grilled, interviewed or challenged, or uses any 'grill' trigger phrase.
---

# Interview

Interview the user relentlessly until you reach a shared understanding.
Map this as a **design tree**: every decision branches into the decisions that hang off it.

Work the tree in **rounds**.
The **frontier** is every decision whose prerequisites are already settled: the questions you can ask _now_ without guessing at answers you haven't heard yet.
Ask the whole frontier in one round: give each question a name of two or three words and your recommended answer.
The name is how the user answers the question and how a later round refers to it, so no two questions of an interview share a name.
No question carries a number: a number says nothing about its question, and it shifts when the tree does.
Then wait for the user's answers before the next round.

Format a round like so:

```text
❓ **<question name>**: <question body, might be multiple paragraphs, including multiple choices>

➡️ <your recommended answer>

---

❓ **<another question name>**: <question body, might be multiple paragraphs, including multiple choices>

➡️ <your recommended answer>
```

Only the user's answer settles a decision, and silence is no answer.
A reply that answers some questions says nothing about the others, and the user may never have seen them.
So open every round after the first with one line for each name of the round before it: the answer as you read it, or the word `unanswered`.
A question without an answer is still on the frontier, and its recommendation settles nothing.
Ask it again under its name before the new questions, with its wording and your recommendation brought up to date with the answers you did get.

Each round the user answers reshapes the tree: settled decisions push the frontier outward and unblock questions that depended on them.
Recompute the frontier and ask the next round.
Whatever depends on an unanswered question waits with it.
A question whose answer depends on another question still open in this round belongs to a _later_ round, not this one.

Finding _facts_ is your job, never the user's.
When a frontier question needs a fact from the environment (filesystem, tools, etc.), dispatch a sub-agent to find it; don't ask the user for anything you could look up yourself.
Don't block on it: a running exploration is an unsettled prerequisite, so only the questions downstream of it wait for the sub-agent to report; ask the rest of the frontier now.
The _decisions_ are the user's: put each to them and wait.

The session is done when the frontier is empty: every branch of the design tree visited, every question answered by the user, nothing left silently assumed.
Do not act on it until the user confirms you have reached a shared understanding.

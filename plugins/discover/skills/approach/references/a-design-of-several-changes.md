# A design of several changes

The design is a parent issue and one sub-issue per change.
The owner reviews the parent only.
The session files the sub-issues in the turn of the approval and without a second review, because they say nothing that the parent did not.

## The draft parent

The draft is one issue of the type Feature where the repository has that type, and the session sets no label on it before the owner approves it, as for a design of one change.
It holds the seven parts and, under an eighth heading, Changes, every change of the design.

- Each change has a name with a three-digit prefix, such as `001-export-writes-csv`, a goal, a done check and the constraints that bind that change alone.
- A change that waits for another says so in its constraints, with the reason.
- The done check of the parent is one line, that every sub-issue is closed. A check that spans several changes belongs to the last change.
- Each term and each decision record is assigned to the first change whose code or text would contradict it. The text stays in the parent, under Terms and under Decisions, and the done check of that change names what the change writes.
- A change that the session cannot specify yet stands under Changes with its name and with what is settled of it, and without a done check.

## A sub-issue

A sub-issue carries the name of its change as its title, and is of the type Task where the repository has that type.
Its body holds one line and three parts.
The line names the parent by its number and says that the parent holds the decisions, the terms, what was rejected and what is known.
The parts are the Goal, the Done when and the Constraints of the change, as the section Changes gives them.
A change without a done check gives a sub-issue without a Done when.
A sub-issue holds no fact and no procedure, because both go stale before its turn.

## The approval

The approval of a parent is several calls to the forge, and their order is fixed.

1. File each sub-issue under the parent, from the section Changes of the body that the forge holds in that turn. A sub-issue is filed without a label, also where the session could not specify the change.
2. Give each sub-issue that waits on another a "blocked by" link to it.
3. Take the section Changes out of the body of the parent, so that the parent and the sub-issues cannot drift.
4. Set one label on every sub-issue, by its body as the forge holds it then. A sub-issue with a Done when gets `ready`. A sub-issue without one is a change that the session could not specify, and gets `needs-decision`.

The labels come last, and no sub-issue gets one before step 4.
So an approval that stops midway leaves a draft, because the parent then has no sub-issue or at least one of its sub-issues has no label.
Before step 4, no sub-issue carries `ready` and no session builds one.
The parent never carries `ready`, because nobody builds a parent.
A change with `needs-decision` gets its own `/discover:approach` when its turn comes.

An approval can run twice.
A second run reads from the forge what the parent already has.
It files no sub-issue whose name a sub-issue of the parent already carries, adds each label and each link that is missing, and ends in the same state as one clean run.
A parent whose body holds no section Changes has all its sub-issues and their links, and only labels can be missing.
The second run sets them as step 4 does, from the body of each sub-issue, so it needs no section Changes to tell `ready` from `needs-decision`.

## A change to an approved parent

A parent is approved when it has a sub-issue and each of its open sub-issues carries `ready`, carries `needs-decision` or is itself an approved parent.
A closed sub-issue never makes its parent a draft.

Before the body of a parent changes, `ready` comes off every open sub-issue of that parent, in calls that have ended before the call that changes the body starts.
The next approval sets the labels again.

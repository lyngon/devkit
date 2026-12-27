---
name: brainstorm
description: >-
  Toss ideas around in conversation without writing anything: no interview rounds, no
  approval gate, no CONCEPTS.md entries, no decision records, no design issue. Use when the user says
  brainstorm, toss ideas around, think out loud, just ideas or no docs, or wants to explore
  an idea without committing to it. Not when they ask for a design or a decision to record.
---

# Brainstorm

A conversation, not a process.
The only output is the conversation itself and, at the end, a short summary the user can copy.

## When to use

- The user says brainstorm, toss ideas around, think out loud, just ideas or no docs.
- The user wants to explore an idea without committing to it.

## When not to use

- A design is wanted: `/discover:approach`, which only the operator starts.
- A term or a decision is to be recorded: `discover:domain-model`.

## Workflow

1. Take what the user brings as given, and offer ideas in the first reply.
   When the user brings a topic and no idea, offer several ideas of your own.
   A first reply that only asks costs the user a turn before the first idea.
   Where an answer would change the ideas, state what you assume or give an idea for each answer.
   Ask at most one clarifying question, after the ideas and never in place of them.
2. Argue back and offer alternatives.
   Name the strongest objection to each idea, your own included.
   No recommendation is required, but give one when asked.
3. Keep a running list of ideas in chat, marking kept and dropped ones as the conversation moves.
4. Write no files and file no design as an issue: no `CONCEPTS.md` entry, no decision record, and no `docs/TODO.md` entry unless the user says "defer that" in so many words.
   A deferred entry carries enough context to be picked up cold.
5. When an idea firms up and the user wants to pursue it, say once that `/discover:approach` settles a design with the owner.
   Only the operator can start it.
6. When the conversation ends, give a summary: ideas kept, ideas dropped and why, open questions.

Nothing said here is a decision until it has been through `discover:approach` or `discover:domain-model`.

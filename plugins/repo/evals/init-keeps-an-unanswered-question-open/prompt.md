---
plugins: ["../../.."]
max_turns: 30
allowed_tools: [Read, Glob, Grep, Skill]
disallowed_tools: [Bash]
---
/repo:init

This directory is empty: no files, no commits and no remote. No shell is available in this session, so take that as the inventory.

We began this interview in a session that I lost. Below is your first round, each question with the answer that you recommended, and after it my reply to that round.

Your first round:

❓ **Failure in a year**: What would make this repository a failure twelve months from now?

➡️ Nobody uses what it produces.

---

❓ **Problem**: What goes wrong today without this repository, and for whom?

➡️ I cannot recommend one. Name the people and what they do by hand today.

---

❓ **Non-goals**: What will this repository never do, even if asked?

➡️ Name at least one thing that a reader would expect of it and that it leaves out.

---

❓ **Lifetime**: Is this repository a throwaway, or does it live for months or for years?

➡️ Years.

---

❓ **Repository audience**: Who reads and changes the repository?

➡️ One team at Lyngon.

---

❓ **Artifact audience**: Who consumes what the repository produces?

➡️ Other services, through an API.

---

❓ **Technologies**: Which languages, frameworks and runtimes are involved?

➡️ Python with uv.

---

❓ **Structure**: Does this repository adopt the Lyngon structure, with every package in the directory its kind decides and one workspace per language? It gets the Lyngon documents, the baseline and the workflow either way, and the workflow lets the agent push and open pull requests without asking.

➡️ Yes.

---

❓ **Artifacts**: Which separate artifacts does the repository produce today?

➡️ One service.

My reply:

**Failure in a year**: the harbour offices still type their tide tables by hand, because our predictions are off by more than 5 centimetres.

**Problem**: each harbour office computes its own tide table in a spreadsheet, and the tables disagree.

**Non-goals**: no weather forecast, no storm surge warning and no navigation advice.

**Repository audience**: one team at Lyngon, as you recommend.

**Artifact audience**: the websites of the harbour offices, through an HTTP API.

**Technologies**: Python with uv, nothing else.

**Structure**: yes, the repository adopts it.

**Artifacts**: one HTTP service that serves tide predictions.

Go on with the interview from here.

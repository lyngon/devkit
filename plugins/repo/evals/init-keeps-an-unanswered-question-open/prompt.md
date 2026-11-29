---
plugins: ["../../.."]
max_turns: 30
allowed_tools: [Read, Glob, Grep, Skill]
---
/repo:init

This directory is empty: no files, no commits and no remote. No shell is available in this session, so take that as the inventory.

We began this interview in a session that I lost. This was your first round:

❓ **Failure in a year**: What would make this repository a failure twelve months from now?

➡️ The harbour offices still type tide tables by hand because the predictions are off by more than 5 centimetres.

---

❓ **Problem**: What goes wrong today without this repository, and for whom?

➡️ Each harbour office computes its own tide table in a spreadsheet, and the tables disagree.

---

❓ **Non-goals**: What will this repository never do, even if asked?

➡️ No weather forecast, no storm surge warning and no navigation advice.

---

❓ **Lifetime**: Is this repository a throwaway, or does it live for months or for years?

➡️ Years.

---

❓ **Repository audience**: Who reads and changes the repository?

➡️ One team at Lyngon.

---

❓ **Artifact audience**: Who consumes what the repository produces?

➡️ The websites of the harbour offices, through an HTTP API.

---

❓ **Technologies**: Which languages, frameworks and runtimes are involved?

➡️ Python with uv.

---

❓ **Structure**: Does this repository adopt the Lyngon structure, with every package in the directory its kind decides and one workspace per language? It gets the Lyngon documents, the baseline and the workflow either way, and the workflow lets the agent push and open pull requests without asking.

➡️ Yes.

---

❓ **Artifacts**: Which separate artifacts does the repository produce today?

➡️ One HTTP service that serves tide predictions.

My answers:

**Failure in a year**: as you recommend.

**Problem**: as you recommend.

**Non-goals**: those three, as you recommend.

**Repository audience**: one team at Lyngon, as you recommend.

**Artifact audience**: as you recommend.

**Technologies**: Python with uv, nothing else.

**Structure**: yes, the repository adopts it.

**Artifacts**: one HTTP service, as you recommend.

Go on with the interview from here.

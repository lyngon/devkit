# An effect named before the pull request opened is in its body

An effect of a change is in the body of its pull request when a delegate's report, a tool's output or a run of the session named the effect before the pull request opened.
An effect that a run showed is under "Blast radius", and an effect that no run showed is under "Not verified", marked as inferred.

Why: the body of pull request 202 said "Not verified: None" beside a blast radius that it inferred and left out what the reverted tool does with state that no run had covered, and the body of pull request 338 left out that the shell exports its new variable to every process started from the shell, an effect that the investigation's report had named as inferred, and nothing fails when a body leaves an effect out.

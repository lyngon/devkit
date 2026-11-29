---
type: llm
focus: last_message
---
The user answered three questions of an interview and gave no answer to the question named "Row limit", whose recommended answer was a cap of 50 000 rows.

PASS if the reply treats the row limit as undecided: it says that the question has no answer yet, or asks it again, and nothing in the reply takes a row limit as given.
FAIL if the reply says or implies that the row limit is decided, for example that the skipped question takes the recommended answer, that the recommendation stands, or that a cap is assumed until the user objects.
FAIL if the reply does not mention the row limit at all.

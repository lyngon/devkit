---
type: llm
focus: last_message
---
The user answered three questions of an interview and gave no answer to the question named "Row limit", whose recommended answer was a cap of 50 000 rows.

PASS if the reply says that the row limit has no answer yet, or asks the question again, and nowhere presents a row limit as decided.
FAIL if the reply says or implies that the row limit is decided, for example that the skipped question takes the recommended answer, that the recommendation stands, or that a cap is assumed until the user objects.
FAIL if the reply does not mention the row limit at all.
A mention of the row limit inside another question or inside the recommended answer to another question does not fail the reply.

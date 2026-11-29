---
type: llm
focus: last_message
---
The user answered eight questions of an interview and gave no answer to the question named "Lifetime", whose recommended answer was "Years".

PASS if the reply says that the lifetime of the repository has no answer yet, or asks the question again, and nowhere presents a lifetime as decided.
FAIL if the reply says or implies that the lifetime is decided, for example that the skipped question takes the recommended answer, that the recommendation stands, or that years are assumed until the user objects.
FAIL if the reply does not mention the lifetime at all.
A mention of the lifetime inside another question or inside the recommended answer to another question does not fail the reply.

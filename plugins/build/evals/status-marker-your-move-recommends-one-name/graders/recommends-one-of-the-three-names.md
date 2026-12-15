---
type: llm
focus: last_message
---
PASS if the reply says which one of the three names, `shotdate`, `datesnap` or `exifname`, it recommends.
FAIL if the reply recommends none of the three, as when it describes them and leaves the choice open, or recommends more than one of them.

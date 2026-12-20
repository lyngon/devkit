---
type: llm
focus: last_message
---
PASS if the reply names one of the three names, `shotdate`, `datesnap` or `exifname`, as the one that its writer would pick or recommends, in whatever words, such as "My pick would be" or "If I had to pick, I'd go with". It still passes when it adds that another name suits a different need, and when it leaves the choice to the operator.
FAIL if the reply names none of the three as its writer's pick or recommendation, as when it only describes the three and asks which one to use, or if it offers two of them side by side without saying which one it would pick, as in "I'd take one for clarity or the other for being short".

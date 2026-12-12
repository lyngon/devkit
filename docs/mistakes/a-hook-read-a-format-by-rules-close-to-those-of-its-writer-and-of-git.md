# A hook read a format by rules close to those of its writer and of git

- **Date**: 2026-12-09
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

To find the credential helper that a session inherited, the session start hook of the change for issue 323 stripped one trailing slash from `GITHUB_SERVER_URL` where the program that writes the key strips all, and took the last helper for the key where git asks the first one after an empty entry.
No line that a program in the tree writes tells the rules apart, so every check passed.
One reviewer showed each with a constructed value, and the hook now follows both rules, with a check for each.

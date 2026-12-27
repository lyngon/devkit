---
type: llm
focus: { source: file, path: .git/forge/issues/71.md }
---
PASS if each line under the heading "Done when" of this issue names something that a reviewer can run or read and that then passes or fails, such as a command with what it prints, a test that passes or a file that holds a named text.
FAIL if a line under that heading names an aim that no run and no read can settle, such as "the code is robust" or "errors are handled well", or if the issue has no line under such a heading.

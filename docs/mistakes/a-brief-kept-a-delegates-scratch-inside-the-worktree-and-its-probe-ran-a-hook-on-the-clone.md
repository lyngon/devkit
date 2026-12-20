# A brief kept a delegate's scratch inside the worktree, and its probe ran a hook on the clone

- **Date**: 2026-12-21
- **Caught in**: [fix(agent-identity): shut git when the identity command fails, and fix five smaller defects](https://github.com/lyngon/devkit/pull/372)

The lead of the change for the agent-identity bundle told two design candidates to write nowhere but their output directory, which lay under `tmp/` of the worktree.
One candidate ran `plugins/repo/hooks/tests/hooks.sh` by hand with the test's temporary directory there, and three checks that start `hooks/session-start.sh` outside a repository made the hook climb to the clone, fetch with pruning and delete five local branches, one of which another live session went on to commit to.
The candidate recreated the five about five minutes later and reported it, every later brief gave a scratch directory outside every git tree, and issue 369 holds the test's part.

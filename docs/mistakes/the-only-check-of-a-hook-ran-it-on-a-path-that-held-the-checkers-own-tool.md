# The only check of a hook ran it on a PATH that held the checker's own tool

- **Date**: 2026-12-13
- **Caught in**: [fix(devenv): add the programs of the bash hooks to the script tools](https://github.com/lyngon/devkit/pull/359)

The change for issue 322 gave the `conventions` plugin's hook no test of its own, because the check of the eval histories replays that hook on bash and the script tools.
The PATH of that check also holds the `yq` that the program runs itself, so a hook that ran `yq` passed every check, which the pull request listed as inferred where one free run could show it.
The review of the work trail named the run, the check exited 0 with `yq` in the hook and 1 with `jq`, and the hook now has a fixture test on bash and the script tools alone.

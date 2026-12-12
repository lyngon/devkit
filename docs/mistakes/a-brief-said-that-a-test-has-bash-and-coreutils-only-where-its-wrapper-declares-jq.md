# A brief said that a test has bash and coreutils only where its wrapper declares jq

- **Date**: 2026-12-12
- **Caught in**: [fix(repo): escape every control character in the hook's context](https://github.com/lyngon/devkit/pull/344)

The lead of the change wrote "The test harness has bash and coreutils only" into the delegate's brief without reading `testRepoHooks` in `devenv.nix`, which declares jq.
The delegates then compared the hook's JSON with literals that they had escaped by hand, and a wrong table with a matching wrong literal would have passed.
The review named the declared jq, and the check now reads the hook's output back with it.

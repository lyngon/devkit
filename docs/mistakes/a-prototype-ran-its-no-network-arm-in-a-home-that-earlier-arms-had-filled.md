# A prototype ran its no-network arm in a home that earlier arms had filled

- **Date**: 2026-12-21
- **Caught in**: [fix(devkit): give a command for skill-creator's scripts that imports PyYAML](https://github.com/lyngon/devkit/pull/368)

To learn whether a test of the `nix-shell` command of issue 339 needs the network, the lead ran three arms from one scratch `HOME`, the third in a network namespace without interfaces, and told the owner that the command needs none.
The implementer's test then failed without the network, and a probe with a fresh home for each arm showed why: there Nix downloads `flake-registry.json` before it runs the command.
The home of the test now carries a `nix.conf` that turns that registry off.

# Two pages gave a command that runs nothing as it stands

- **Date**: 2026-12-21
- **Caught in**: [fix(devkit): give a command for skill-creator's scripts that imports PyYAML](https://github.com/lyngon/devkit/pull/368)

The change for issue 339 put the `nix-shell` line that the owner had decided into `create.md` and the catalog page of `skill-creator`, under the sentence "Run them through this command", and the lead accepted the pages after runs that each appended `--run` themselves.
Run as the pages gave it, in one Bash call, the line starts a shell that ends at once, and a `python3` after it still fails to import `yaml`.
The review of the work trail named it, one run showed it, and both pages now say that the command of the script goes after `--run`.

# A body inferred an effect on nix develop that one run refuted

- **Date**: 2026-12-10
- **Caught in**: [fix(devenv): keep the Python modules of the shell's packages off PYTHONPATH](https://github.com/lyngon/devkit/pull/338)

The body of pull request 338 listed `nix develop` under "Not verified" and gave an inference in place of a run: started from the shell, it would lose its Python packages, since the setup hook reads the inherited `dontAddPythonPath`.
The lead had measured `nix-shell -p` from inside the shell minutes before and did not run `nix develop` beside it.
The review ran it, and the lead's own run inside the shell of the branch then showed the same: `nix develop` imports the package with the variable and without it, with 2 `PYTHONPATH` entries each time.

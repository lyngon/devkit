# A change to the CI step left a second reference telling adopt mode to update one input alone

- **Date**: 2026-12-26

The change for issue 395 made the workflows of `repo:init` install the devenv of the nixpkgs revision that `devenv.lock` pins, and wrote into `repo-files.md` that `devenv update nixpkgs` moves that revision.
The reference `devenv.md` of the same skill told adopt mode to update the `devenv` input alone, and the lead had printed 45 of its lines and judged the sentence untouched.
The review of the work trace read the two references side by side, and the passage now says when adopt mode updates the `nixpkgs` input too.

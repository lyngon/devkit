# A brief put the checks of one plugin's cases into the test of another plugin

- **Date**: 2026-12-27
- **Caught in**: [feat(discover): file the design of approach as issues](https://github.com/lyngon/devkit/pull/410)

The lead's brief for the eval cases of `discover:approach` sent the checks of their graders into `plugins/build/tests/eval-graders.sh`, where the helpers were, and that file grew from 963 to 1,408 lines.
`plugins/discover/tests/` existed since the same change.
Two reviewers of the branch named it, and the checks now run in a test of `discover` that shares one helpers file with the test of `build`.

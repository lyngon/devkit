# A brief barred a case, and the delegate left out the line that handles it

- **Date**: 2026-12-22
- **Caught in**: [fix(repo): refuse to run the hooks test with its temporary directory in a working tree](https://github.com/lyngon/devkit/pull/379)

The lead of the change for issue 369 wrote into the implementer's brief that a symbolic link gets no case, because no real run had shown one, and meant the checks of the guard.
The implementer's new test built the working tree that it expects from a temporary directory that it never resolved, the class that `a-check-built-its-expected-text-from-a-temporary-directory-that-it-never-resolved.md` records for the test beside it, and its report said of the gap "no mechanism added".
A run of the fix round showed the first check fail falsely under a `TMPDIR` that is a symbolic link, and the test now resolves its directory as two of its siblings do.

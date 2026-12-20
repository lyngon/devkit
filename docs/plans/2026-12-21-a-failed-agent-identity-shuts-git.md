# A failed agent-identity at a session start shuts git too

The design for issue 336, chosen from two candidates of an arena.
The change that builds it removes this file.

## Problem

When `agent-identity session` exits non-zero at a session start, the hook `plugins/repo/hooks/export-environment.sh` writes one line, a `GH_TOKEN` that GitHub rejects, and tells the session that agents cannot reach GitHub.
git still acts as the operator, or as the App that the session's process inherited.
The owner decided on 2026-12-13 that git is shut too.

The shape is not obvious, because everything that the program's own closed door relies on is missing on this path.
The program cannot be the credential helper, since the program is what failed or is gone.
`GITHUB_SERVER_URL` cannot name the server to close, since it may be what is broken.
In the one real session that showed the defect, it was `ftp://nowhere` while the inherited App served `github.com`.
The lines are read by bash and by zsh, they follow the entries that the reading shell already holds, and the hook and the program change apart.

## Usage (caller's view)

A Bash command of a session whose identity command failed:

```text
$ printf 'protocol=https\nhost=github.com\n\n' | git credential fill
fatal: credential helper '!agent_identity_failed() { echo quit=1; }; agent_identity_failed git-credential' told us to quit
$ git ls-remote git@gitlab.example:acme/widgets.git
fatal: transport 'ssh' not allowed
$ echo "$GH_TOKEN"
agent-identity-failed
```

The session's context says that agents cannot reach GitHub because the command failed, that git gets no credentials for any host and opens no ssh connection, and what the command printed.
A session that a command of that session starts, and that sets up no identity of its own, gets the existing sentence of a closed door, with "or the agent-identity command failed" added.

## Shape

On the failure path the hook writes these lines after the loader's, in place of the one line of today:

```sh
export GH_TOKEN='agent-identity-failed'
export GIT_CONFIG_COUNT=${GIT_CONFIG_COUNT+${GIT_CONFIG_COUNT#"${GIT_CONFIG_COUNT%%[1-9]*}"}}
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 0))=credential.helper
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 0))=''
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 1))=credential.helper
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 1))='!agent_identity_failed() { echo quit=1; }; agent_identity_failed git-credential'
export GIT_CONFIG_KEY_$((GIT_CONFIG_COUNT + 2))=protocol.ssh.allow
export GIT_CONFIG_VALUE_$((GIT_CONFIG_COUNT + 2))=never
export GIT_CONFIG_COUNT=$((GIT_CONFIG_COUNT + 3))
```

- The lines take no input and name no server, so no value of `GITHUB_SERVER_URL` can aim them at the wrong host.
- `credential.helper` without a value empties git's list of helpers for every host, whatever key a helper came from.
- The helper is a shell function inside the entry, so no file can be gone when git asks it. It answers `quit=1`, without which git goes on to askpass or a prompt.
- `protocol.ssh.allow=never` refuses the ssh transport, where a push would go out with the operator's own key.
- The count is read as `git_config` in `devenv/agent-identity.py` reads it since issue 352, in the same two forms of line.

The helper ends in the word `git-credential`, the shape that `inherited_git` reads as a helper that refuses.
So the reader gains one operand, the key `credential.helper` beside `credential.<server>.helper`, and no new state, row or pattern.
The row for a helper that refuses beside a rejected token gains the words "or the agent-identity command failed".
The helper's text and the token are each written once in the hook.
How the hook produces the lines, as constant text or through a small function, is the implementer's choice, and one check compares the written lines whole.

The design does not find out which host is GitHub, removes no entry that the process holds, leaves the git author alone and changes no code of the program.

## Synthesis decision

Two candidates on the same model arrived at the same door without seeing each other.
Candidate 2 is the base: its helper keeps the shape that the reader already knows, where candidate 1 recognized its helper by equality with a text that could then never change.
From candidate 1 comes reading the count once, in the form that the fix of issue 352 gave the program, and the run of the helper under `bash --posix` and dash.
The lead's scores tied at 27 of 30 and the judge's at 26 of 30, and both picked candidate 2.
Rejected: a stand-in of the hook's own lines in the test, a door written before the command runs, and dropping the row for a rejected token without a git identity, which the line of an older hook still leaves.

## Tradeoffs accepted

- We accept that a failed identity command shuts git for hosts other than GitHub, and every ssh connection, in exchange for a door without a clause about servers. A new session ends it.
- We accept that a session below the failed one keeps other hosts and ssh shut, also where its own start resolves an App for GitHub, in exchange for ordinary entries that any later start stacks on.
- We accept a second copy of the count's reading, in the hook beside the program, because the two ship apart. A check holds the hook's copy to the program's.
- We accept a trailing word `git-credential` that the shell function ignores, in exchange for one reading rule.
- We accept one sentence for two kinds of closed door in a nested session. The first session's own message names the cause.

## Alternatives considered

- The program's door ported to bash, for a server that the hook derives from `GITHUB_SERVER_URL`: the hook would parse in bash the variable that made the program fail, and an inherited App on another server would stay open.
- A door for `https://github.com` alone, as constant text: it leaves a GitHub Enterprise server open.
- A program that never fails: `closed` needs the server that could not be read, a file that is gone prints nothing, and repositories pin older baselines.
- `GIT_ALLOW_PROTOCOL=file` as the only line: `git credential fill` still printed the operator's password in candidate 1's run.

## Open questions and risks

- Is every host the scope that the owner wants, or GitHub alone? The lead applied every host as the default.
- A process that holds `GIT_ALLOW_PROTOCOL` with `ssh` keeps ssh open under the door. No real session showed one.
- A `.netrc`, a token inside a remote's URL and `http.extraHeader` need no helper, so the door does not close them, as the program's door does not. Inferred, not run.
- Tools that call git from a Bash command inherit the entries, so a fetch of a `git+ssh` input by nix or devenv is refused in such a session. Inferred, not run.

## Next implementation step

Write the two checks of the issue's done check into `plugins/repo/hooks/tests/hooks.sh`, see them fail on the hook as it is, then write the door.

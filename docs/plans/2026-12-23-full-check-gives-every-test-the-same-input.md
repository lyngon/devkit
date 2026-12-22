# The full check gives every test the same input

The design of the fix for issue 382, synthesized from two candidates through `build:arena`.

## Problem

`devenv test` hands its own standard input to the `enterTest` script, and the function `declared_tools_only` of the root `devenv.nix` hands it on to every test.
When that input is a socket, a `bash -c` at shell level 1 inside a test runs `/etc/bashrc` and `~/.bashrc` before its command string, and the NixOS `/etc/bashrc` replaces the declared PATH.
One run of `devenv test` at `9370271` under a socket ended with `test-live-mutation: 2 failure(s)`, and one run with `/dev/null` passed.
The fix is one redirect.
The check that fails without the fix is what makes the shape non-obvious: `declared_tools_only` is a shell function inside a Nix string, and a test is a child process that cannot call a function of its parent shell.
Either the function becomes a program that a test can start, or the check moves to where the function is.

The design keeps these constraints.
The fix lies in the root `devenv.nix`, because no run showed a failure in the git hook phase, in `.test.sh` or in another repository.
The 43 lines of `enterTest` that call the function stay as they are.
The check opens a socket of its own and brings its own startup file, so that it fails without the fix whatever starts `devenv test`.

## Usage (caller's view)

Whoever adds a test writes one line, and the line never names its input:

```nix
declared_tools_only ${lib.getExe testLiveMutation}
```

Whoever starts the full check gets the same result from a terminal, from a CI step and from a call whose standard input is a socket:

```sh
devenv test
```

When the function loses its redirect, the full check stops at the check, ahead of every test.
The message names the function and shows what the start printed.

## Shape

One file changes, `devenv.nix`, in two places.

```nix
let
  # A store directory whose only file is `.bashrc`, which echoes one line.
  # The check gives it to one bash as HOME, so a read of a startup file shows
  # in the output on any machine, with or without an /etc/bashrc.
  homeWhoseStartupFileSpeaks = throw "not implemented";
in
{
  enterTest = ''
    declared_tools_only() {
      env -i HOME="$HOME" "$@" </dev/null
    }

    # The check: plain statements of the script that defines the function.
    what_a_start_under_a_socket_prints=$(
      HOME=${homeWhoseStartupFileSpeaks} declared_tools_only ${lib.getExe pkgs.bash} \
        -c 'echo "the command ran"' </dev/udp/127.0.0.1/9
    )
    # not implemented: fail with a message unless the output is exactly `the command ran`,
    # and print one `ok` line otherwise.

    declared_tools_only ${lib.getExe validateMarketplace}
    # ... the other 42 lines, unchanged ...
  '';
}
```

The contract of `declared_tools_only` is the only data of the change.
A program that the function starts gets `HOME` as its whole environment, `/dev/null` as its standard input, and the output streams of the script.

The decisions that carry the design:

- The redirect sits in the function and not once at the head of the script. A redirect on a call wins over the input of the script, so only the function placement can be proven by a call in the same script (candidate 2 measured the script-wide variant red in 6 of 6 starts of its stand-in).
- The check calls the function that the 43 lines call, in the same shell. Nothing extracts the text or runs a copy of it, per `test-behavior-not-implementation`.
- bash opens `/dev/udp/127.0.0.1/9` as a connected socket with no program that listens, and takes it for a network connection at startup (candidate 2 measured both in its stand-in). The check needs no server, no port of its own and no temporary directory.
- The check starts bash directly and no test wrapper. Every process below the function inherits the input that the function sets, which is how the socket reached line 249 of `plugins/build/tests/live-mutation.sh`.
- The assertion compares the output with the literal `the command ran`. It does not assert that the input is the file `/dev/null`.
- The check stands first. Under a socket and without the fix, the first red line then names the cause, where `test-live-mutation` fails minutes later with a `python3` that is not found.

The interface is the function with the signature that it has today.
It now hides two decisions, the empty environment and the fixed input, and a person who adds a test learns neither.

## Synthesis decision

Candidate 2 is the base.
The lead scored candidate 1 at 15 of 18 and candidate 2 at 16, and the judge scored them 14 and 16, both runners and the judge on the same model as the lead.
Both readers gave the same reason: the check of candidate 2 runs the real function, where candidate 1 proves a program and leaves the link from the function to the program unchecked.

Candidate 1 made the function a program `declared-tools-only` that Nix builds, with a Python check that starts the program under a pair of Unix sockets.
Its case for a program rested on the premise that bash cannot open a connected socket without a listener, which the UDP socket of candidate 2 contradicts.

Taken from candidate 1 and from the judge:

- The pull request names what the fix leaves out: a hand run of one line of the built script, and a line of `enterTest` that does not go through the function.
- The failure message says what the start printed and names the function. It does not repeat the function body, so that a change of the fixed input is one edit.

Rejected:

- The environment check of candidate 1 for `-i` and `HOME="$HOME"`, two clauses that this change does not write.
- A file under `scripts/tests/` that `enterTest` sources after the definition, the judge's idea for a check that ShellCheck reads. The file would run only inside one shell that defines a function and two paths for it, which costs the reader more than the lint gives for about ten statements.
- A push of the red commit alone, to measure the check on a CI runner. `build:pull-request` pushes a head whose full check is green.

## Tradeoffs accepted

- We accept about ten statements of bash in `enterTest` that ShellCheck never reads, in exchange for a check that calls the one real function.
- We accept a UDP socket to the loopback interface, where a session gives a socket of another kind, in exchange for a socket that needs no listener. The full check needs loopback already: `devenv/tests/agent-identity.sh` opens `/dev/tcp/127.0.0.1/<port>`.
- We accept a check of the function only. A line of `enterTest` that does not go through the function gets the raw input, and no check says so.
- We accept that every test gets `/dev/null` also where it got a terminal before. One green run of the full check under `/dev/null` is the evidence that no test needs a terminal.
- We accept no check on every run that the socket still makes bash read a startup file. The red run of the commit before the fix proves it once.

## Alternatives considered

- **A program between the full check and each test** (candidate 1). It is linted and can be started by hand, and it hides the same redirect. It lost because the check proves the program and not the wiring, and because it adds two derivations, a Python file and a process for each start.
- **`exec </dev/null` once at the head of `enterTest`.** It also covers `.test.sh`. It lost because no check inside the script can put a socket in front of it.
- **The function text as a Nix binding that `enterTest` and a test wrapper both interpolate.** The wrapper proves a second instance of the text in another process, and `enterTest` can stop using the binding with the check green.
- **A check of `readlink /proc/self/fd/0`.** It pins the device and not what a test observes.

## Open questions and risks

- Does the check go red on a CI runner without the fix? It is inferred from the same bash build and not measured.
- Does a later bash still take a UDP socket for a network connection? If not, the check passes without proving anything, and nothing fails.

## Next implementation step

Add `homeWhoseStartupFileSpeaks` and the check to `devenv.nix` with the function unchanged, read the red message of `devenv test`, and commit that ahead of the one redirect.

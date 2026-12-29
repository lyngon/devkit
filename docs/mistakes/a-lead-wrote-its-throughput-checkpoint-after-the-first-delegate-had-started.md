# A lead wrote its throughput checkpoint after the first delegate had started

- **Date**: 2026-12-29

The Feature playbook of `build:auto` asks for the throughput checkpoint, one line a dimension, before any fan-out and again at each phase boundary.
The lead of the change for issue 393 wrote it as one row of its work trace six seconds after it had started the first delegate, with two of its four lines missing, and at no phase boundary.
Its own audit of the trail added the missing lines, and the reviewer of the work trace named the timing and the boundaries.

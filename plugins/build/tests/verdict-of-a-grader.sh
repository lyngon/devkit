#!/usr/bin/env bash
# Prints `passes` or `fails` for one `regex` grader of an eval case, read in
# the current directory as the harness reads it in the working directory of a
# run. Takes the grader file, then the file that lists the paths the run
# created and the file that stands in for the trace, for a grader whose target
# is one of the two, and then the `result` event of the last turn of a run, one
# line of its trace, for a grader without a target, which reads the last reply.
#
# The harness matches a pattern as a JavaScript regular expression, so Node
# evaluates it here. Python's `$` also matches before a last line break, and a
# pattern that reads the end of a file can pass there and fail in a run. The
# target `files` is the paths that the run created, without a file that the
# seed wrote and the run changed or wrote again, and a grader on a file that is
# gone fails.
set -euo pipefail

# shellcheck disable=SC2016  # JavaScript, whose template literals the shell must not expand
verdict_of_a_grader='
const fs = require("node:fs");
const [created, trace, resultOfTheLastTurn] = process.argv.slice(1);
const grader = JSON.parse(fs.readFileSync(0, "utf8"));
if (grader.type !== "regex") throw new Error(`a ${grader.type} grader reads no working directory`);
if (grader.match !== undefined && grader.match !== "not_contains") throw new Error(`match: ${grader.match}`);
const text = () => {
  if (grader.target === undefined) return JSON.parse(fs.readFileSync(resultOfTheLastTurn, "utf8")).result;
  if (grader.target === "files") return fs.readFileSync(created, "utf8");
  if (grader.target === "trace") return fs.readFileSync(trace, "utf8");
  if (grader.target?.source !== "file") throw new Error(`target: ${JSON.stringify(grader.target)}`);
  return fs.existsSync(grader.target.path) ? fs.readFileSync(grader.target.path, "utf8") : undefined;
};
const read = text();
const found = read !== undefined && new RegExp(grader.pattern, grader.flags ?? "").test(read);
console.log(read !== undefined && found === (grader.match !== "not_contains") ? "passes" : "fails");
'

yq --front-matter=extract --output-format=json '.' "$1" | node -e "$verdict_of_a_grader" "${@:2}"

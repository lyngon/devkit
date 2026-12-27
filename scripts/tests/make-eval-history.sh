#!/usr/bin/env bash
set -euo pipefail

tree=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
program=$tree/scripts/make-eval-history.py
updater=$tree/scripts/update-eval-histories.py
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

# The paths of a made-up recording, laid out as a start of compare-evals lays them out.
start=/run/user/4242/scratch/compare-evals-ab_12
checkout=$start/0a1b2c3
sandbox=$start/tmp/claude-eval-Zz9
home=$sandbox/home
login=$(id -un)
host=$(uname -n)

# write_transcript <file>: a transcript with one record of each shape that Claude Code 2.1.347 writes and the
# program reads, every value made up.
write_transcript() {
  cat >"$1" <<'EOF'
{"type":"api-request-route","provider":"anthropic","credential":"login","sessionId":"5e55"}
{"type":"queue-operation","operation":"enqueue","timestamp":"2026-01-01T00:00:00.000Z","sessionId":"5e55","content":"Add the totals."}
{"parentUuid":null,"isSidechain":false,"promptId":"p1","type":"user","message":{"role":"user","content":"Add the totals. The tool is /run/user/4242/scratch/compare-evals-ab_12/0a1b2c3/plugins/one/tool.py."},"uuid":"u1","cwd":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","sessionId":"5e55","version":"2.1.347","gitBranch":"main"}
{"parentUuid":"u1","isSidechain":false,"attachment":{"type":"sandbox_instructions","content":"## Bash command sandbox\nThe sandbox denies reads of /home/the-recorder/.ssh."},"type":"attachment","uuid":"m1","cwd":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","sessionId":"5e55"}
{"parentUuid":"m1","isSidechain":false,"attachment":{"type":"environment","snapshot":{"workingDirectory":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","isWorktree":false,"isGitRepo":true,"additionalWorkingDirectories":[],"platform":"linux","shell":"zsh","osVersion":"Linux 6.0.0"}},"type":"attachment","uuid":"m2","cwd":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","sessionId":"5e55"}
{"parentUuid":"m2","isSidechain":false,"attachment":{"type":"session_context","context":{"userEmail":"The user's email address is the-recorder@recording.example."}},"type":"attachment","uuid":"c1","cwd":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","sessionId":"5e55"}
{"type":"api-request-blob","sessionId":"5e55","hash":"b10b","message":{"role":"user","content":[{"type":"text","text":"Base directory: /home/the-recorder/over-the-wire"}]}}
{"type":"api-request","sessionId":"5e55","id":"a1a1","params":{"model":"claude-sonnet-5-5"}}
{"parentUuid":"c1","isSidechain":false,"message":{"model":"claude-sonnet-5-5","id":"msg_01a1b2c3d4e5f6a7b8c9d0e1","type":"message","role":"assistant","content":[{"type":"text","text":"I read the totals. My memory is under /run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/config/projects/-run-user-4242-scratch-compare-evals-ab-12-tmp-claude-eval-Zz9-home-cwd/memory and my settings under /run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/config."},{"type":"tool_use","id":"toolu_01f1e2d3c4b5a6f7e8d9c0b1","name":"Bash","input":{"command":"cat /run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd/totals.txt /run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/.cache/notes"}}]},"requestId":"req_01c1d2e3f4a5b6c7d8e9f0a1","type":"assistant","uuid":"a1","cwd":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","sessionId":"5e55"}
{"parentUuid":"a1","isSidechain":false,"promptId":"p1","type":"user","message":{"role":"user","content":[{"tool_use_id":"toolu_01f1e2d3c4b5a6f7e8d9c0b1","type":"tool_result","content":"12\n30","is_error":false}]},"uuid":"r1","toolUseResult":{"stdout":"12\n30","stderr":"","interrupted":false},"sourceToolAssistantUUID":"a1","cwd":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","sessionId":"5e55"}
{"parentUuid":"r1","isSidechain":false,"message":{"model":"claude-sonnet-5-5","id":"msg_01a2b3c4d5e6f7a8b9c0d1e2","type":"message","role":"assistant","content":[{"type":"tool_use","id":"toolu_01f2e3d4c5b6a7f8e9d0c1b2","name":"Bash","input":{"command":"cat totals.csv"}}]},"requestId":"req_01c2d3e4f5a6b7c8d9e0f1a2","type":"assistant","uuid":"a2","cwd":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","sessionId":"5e55"}
{"parentUuid":"a2","isSidechain":false,"promptId":"p1","type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"Exit code 1\ncat: totals.csv: No such file or directory","is_error":true,"tool_use_id":"toolu_01f2e3d4c5b6a7f8e9d0c1b2"}]},"uuid":"r2","toolUseResult":"Error: Exit code 1\ncat: totals.csv: No such file or directory","sourceToolAssistantUUID":"a2","cwd":"/run/user/4242/scratch/compare-evals-ab_12/tmp/claude-eval-Zz9/home/cwd","sessionId":"5e55"}
{"type":"last-prompt","lastPrompt":"Add the totals of every order to the report of the mon…","leafUuid":"r2","sessionId":"5e55"}
{"type":"last-prompt","lastPrompt":"Add the totals.","leafUuid":"r2","sessionId":"5e55"}
{"type":"cost-state","sessionId":"5e55","totalCostUSD":0.125,"totalDuration":4200}
EOF
  printf '%s\n' "{\"parentUuid\":\"r2\",\"isSidechain\":false,\"message\":{\"model\":\"claude-sonnet-5-5\",\"id\":\"msg_01a3b4c5d6e7f8a9b0c1d2e3\",\"type\":\"message\",\"role\":\"assistant\",\"content\":[{\"type\":\"text\",\"text\":\"The sum is 42. I kept msg_template, submsg_01a1b2c3d4e5f6a7b8c9d0e1 and req_01a1b2c3d4e5f6a7b8c9d0e1f2 as they were. I saw /home/the-recorder/.cache and /run/user/4242/bus and ~/cwd/tmp/notes.txt and grace@recording.example and /etc/profiles/per-user/$login/bin and name-${login^^}-in-capitals and host-$host-of-the-recording\\nand /tmp/claude-4242/notes\\n/home/the-recorder/at-the-start-of-a-line and file:///home/the-recorder/page.html and Grace@RECORDING.EXAMPLE and ./tmp/relative.txt and ~/tmp/of-the-home.txt and a-home-made-name and --tmp-dir and \\\"/home/the-recorder/in-quotes\\\" and projects/-home-the-recorder-notes/memory and projects/-tmp-claude-4242-scratch/memory and projects/-run-user-4242-scratch-compare-evals-ab-12-0a1b2c3/memory and projects/-run-user-4242-scratch-compare-evals-ab-12-tmp-claude-eval-Zz9-home/memory\"}]},\"requestId\":\"req_01c2d3e4f5a6b7c8d9e0f1a2\",\"type\":\"assistant\",\"uuid\":\"a3\",\"cwd\":\"$home/cwd\",\"sessionId\":\"5e55\"}" >>"$1"
}

run() {
  code=0
  out=$(python3 "$program" "$@" 2>&1) || code=$?
}

make_history() {
  run "$1" "$2" --checkout "$checkout" --home "$home" \
    --replace "$sandbox/config=~/.claude" \
    --replace "the-recorder@recording.example=ada@example.com" "${@:3}"
}

check() {
  local label=$1 expected=$2 actual=$3
  if [[ "$actual" == "$expected" ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label"
    echo "  expected: $expected"
    echo "  actual:   $actual"
    echo "  the program printed: ${out//$'\n'/$'\n'  }"
    failures=$((failures + 1))
  fi
}

prints() {
  if grep -qxF -- "$1" <<<"$out"; then echo yes; else echo no; fi
}

of_the_history() {
  jq --slurp --raw-output "$1" "$history"
}

transcript=$tmp/transcript.jsonl
history=$tmp/history.jsonl
write_transcript "$transcript"
make_history "$transcript" "$history"

check "the program exits 0 on a transcript that it can make a history from" "0" "$code"
check "the history holds no record of the wire, of the cost or about the machine, and every other record in its order" \
  "queue-operation - user u1 attachment c1 assistant a1 user r1 assistant a2 user r2 last-prompt - last-prompt - assistant a3" \
  "$(of_the_history 'map(.type + " " + (.uuid // "-")) | join(" ")')"
check "the record that hung off the two machine records, one off the other, hangs off the record above them" \
  "u1" "$(of_the_history '.[] | select(.uuid == "c1") | .parentUuid')"
check "a record without a parent gets none" \
  "false" "$(of_the_history 'map(select(.uuid == null) | has("parentUuid")) | unique | map(tostring) | join(" ")')"
# shellcheck disable=SC2088  # a history names the working directory by these characters, which nothing expands
check "every record names the working directory as ~/cwd" "~/cwd" "$(of_the_history 'map(.cwd // empty) | unique | join(" ")')"
check "the checkout reads ~/devkit" \
  "Add the totals. The tool is ~/devkit/plugins/one/tool.py." "$(of_the_history '.[] | select(.uuid == "u1") | .message.content')"
check "a path of the home reads from ~, in the working directory and beside it" \
  "cat ~/cwd/totals.txt ~/.cache/notes" "$(of_the_history '.[] | select(.uuid == "a1") | .message.content[1].input.command')"
check "the project directory, whose name holds a dash for each slash and for the underscore of the home, reads -cwd, and a --replace swaps the configuration directory around it" \
  "I read the totals. My memory is under ~/.claude/projects/-cwd/memory and my settings under ~/.claude." \
  "$(of_the_history '.[] | select(.uuid == "a1") | .message.content[0].text')"
check "a --replace swaps a text that is no path" \
  "The user's email address is ada@example.com." "$(of_the_history '.[] | select(.uuid == "c1") | .attachment.context.userEmail')"
check "the IDs of a message, a tool call and a request are their prefix and 24 digits, numbered as they first appear" \
  "msg_000000000000000000000001 toolu_000000000000000000000002 req_000000000000000000000003" \
  "$(of_the_history '.[] | select(.uuid == "a1") | [.message.id, .message.content[1].id, .requestId] | join(" ")')"
check "a tool result names its call by the new ID, and a request that two records name has one new ID" \
  "toolu_000000000000000000000002 req_000000000000000000000006 req_000000000000000000000006" \
  "$(of_the_history '[(.[] | select(.uuid == "r1") | .message.content[0].tool_use_id), (.[] | select(.uuid == "a2" or .uuid == "a3") | .requestId)] | join(" ")')"
check "a word that only starts as an ID does, is longer than one or follows other letters stays as it was" \
  "The sum is 42. I kept msg_template, submsg_01a1b2c3d4e5f6a7b8c9d0e1 and req_01a1b2c3d4e5f6a7b8c9d0e1f2 as they were." \
  "$(of_the_history '.[] | select(.uuid == "a3") | .message.content[0].text | split(" I saw ")[0]')"
check "a last prompt that Claude Code cut in a word ends after the word before it, and one that it did not cut stays" \
  "Add the totals of every order to the report of the …|Add the totals." "$(of_the_history 'map(.lastPrompt // empty) | join("|")')"
check "a tool result that is a text, as a failed command leaves it, stays" \
  "Error: Exit code 1" "$(of_the_history '.[] | select(.uuid == "r2") | .toolUseResult | split("\n")[0]')"

check "the report counts the records" "yes" "$(prints "records: 16 read, 10 written to $history")"
check "the report counts the records of the wire" "yes" "$(prints "records dropped that hold what went over the wire: 3")"
check "the report counts the records about the machine" "yes" "$(prints "records dropped that hold the machine of the recording: 2")"
check "the report counts the cost record" "yes" "$(prints "records dropped that hold the cost of the session: 1")"
check "the report counts the IDs" "yes" "$(prints "IDs renamed: 7")"
check "the report gives the cost that the history no longer holds" \
  "yes" "$(prints "cost of the recorded session, which a run of the case no longer reports as its own: 0.125 USD")"
for suspect in /home/the-recorder/.cache /run/user/4242/bus /tmp/claude-4242/notes grace@recording.example \
  ada@example.com "/etc/profiles/per-user/$login/bin" "name-${login^^}-in-capitals" "host-$host-of-the-recording"; do
  check "the report lists $suspect, which the history still holds" "yes" "$(prints "  $suspect")"
done
check "the report lists a path that starts a line of a text" "yes" "$(prints "  /home/the-recorder/at-the-start-of-a-line")"
check "the report lists a path after file://" "yes" "$(prints "  /home/the-recorder/page.html")"
check "the report lists a mail address whose domain is in capitals" "yes" "$(prints "  Grace@RECORDING.EXAMPLE")"
check "the report lists a path up to the quote that ends it" "yes" "$(prints "  /home/the-recorder/in-quotes")"
check "the report lists the name of a project directory under /home and of one under /tmp" \
  "yes yes" "$(prints "  -home-the-recorder-notes") $(prints "  -tmp-claude-4242-scratch")"
check "the report lists the name of the project directory of the checkout" \
  "yes" "$(prints "  -run-user-4242-scratch-compare-evals-ab-12-0a1b2c3")"
check "the report lists the name of the project directory of the home" \
  "yes" "$(prints "  -run-user-4242-scratch-compare-evals-ab-12-tmp-claude-eval-Zz9-home")"
check "the report lists no path that holds /tmp/ under the working directory, after a dot or under the home" \
  "no no no" "$(prints "  /tmp/notes.txt") $(prints "  /tmp/relative.txt") $(prints "  /tmp/of-the-home.txt")"
check "the report lists no dash and home in the middle of a name, and no option that starts with tmp" \
  "no no" "$(prints "  -home-made-name") $(prints "  -tmp-dir")"
check "the report lists nothing of a record that the history does not hold" \
  "no no" "$(prints "  /home/the-recorder/.ssh.") $(prints "  /home/the-recorder/over-the-wire")"

make_history "$history" "$tmp/second.jsonl"
check "the program makes the same history from a history" "$(<"$history")" "$(<"$tmp/second.jsonl")"
check "the report gives no cost where no record holds one" "0" "$(grep -c '^cost of the recorded session' <<<"$out" || true)"

make_history "$transcript" "$tmp/swapped-twice.jsonl" --replace "Add the totals.=Sum the totals." --replace "Sum the=Count the"
check "each --replace swaps its text, the first before the second" \
  "Count the totals. The tool is ~/devkit/plugins/one/tool.py." \
  "$(jq --raw-output 'select(.uuid == "u1") | .message.content' "$tmp/swapped-twice.jsonl")"

# Two things that none of the kept transcripts of Claude Code 2.1.347 showed: a text with the three characters
# beyond the line feed that Unicode ends a line on, each of which JSON allows in a text as it is, and a path as
# the key of an object.
line_ends=$'one\xe2\x80\xa8two\xe2\x80\xa9three\xc2\x85four'
printf '%s\n' "{\"parentUuid\":null,\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":\"$line_ends\"},\"uuid\":\"u1\",\"sessionId\":\"5e55\"}" \
  '{"type":"snapshot","sessionId":"5e55","files":{"/home/the-recorder/named-by-a-key.txt":{"version":1}}}' >"$tmp/unusual.jsonl"
make_history "$tmp/unusual.jsonl" "$tmp/unusual-history.jsonl"
check "the program reads a text that holds a line separator, a paragraph separator and a next-line character as one line" \
  "0|records: 2 read, 2 written to $tmp/unusual-history.jsonl|$line_ends" \
  "$code|$(head -n 1 <<<"$out")|$(jq --raw-output 'select(.uuid == "u1") | .message.content' "$tmp/unusual-history.jsonl")"
check "the report lists a path that is the key of an object" "yes" "$(prints "  /home/the-recorder/named-by-a-key.txt")"

root=$tmp/checkout
mkdir -p "$root/plugins/one/.claude-plugin" "$root/plugins/one/evals/resumes"
echo '{"name": "one"}' >"$root/plugins/one/.claude-plugin/plugin.json"
printf 'schema_version: "1.1"\nname: resumes\ncontext:\n  history_file: history.jsonl\n' >"$root/plugins/one/evals/resumes/case.yaml"
cp "$history" "$root/plugins/one/evals/resumes/history.jsonl"
code=0
out=$(python3 "$updater" --check "$root" 2>&1) || code=$?
check "update-eval-histories accepts the history as the history of a case" \
  "0:update-eval-histories: ok, each history records what its hooks print at head (1 checked)" "$code:$out"

refused=$tmp/refused.jsonl
refusal() {
  rm -f "$refused"
  make_history "$1" "$refused" "${@:2}"
  if [[ -e $refused ]]; then
    echo "$code and a history: $out"
  else
    echo "$code and no history: $out"
  fi
}

cut_short=$tmp/cut-short.jsonl
write_transcript "$cut_short"
printf '{"type":"last-prompt","lastPro' >>"$cut_short"
refused_for=$(refusal "$cut_short")
check "the program refuses a transcript whose last line a copy cut short, with what Python says of the line" \
  "1 and no history: make-eval-history: $cut_short:17: is no JSON: " "${refused_for%%Unterminated*}"

no_object=$tmp/no-object.jsonl
echo '["a list"]' >"$no_object"
check "the program refuses a line that is no JSON object" \
  "1 and no history: make-eval-history: $no_object:1: is no JSON object" "$(refusal "$no_object")"

check "the program refuses a transcript that is not there" \
  "1 and no history: make-eval-history: $tmp/missing.jsonl: No such file or directory" "$(refusal "$tmp/missing.jsonl")"
check "the program refuses a --replace without an equals sign" \
  "1 and no history: make-eval-history: --replace the-recorder: write it as <old>=<new>" \
  "$(refusal "$transcript" --replace the-recorder)"
check "the program refuses an empty text to replace, which every place of a text holds" \
  "1 and no history: make-eval-history: --checkout, --home and the <old> of --replace each name a text, and one of them is empty" \
  "$(refusal "$transcript" --replace =ada)"

if ((failures > 0)); then
  echo "make-eval-history tests: $failures failed" >&2
  exit 1
fi
echo "make-eval-history tests: ok"

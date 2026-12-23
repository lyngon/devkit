#!/usr/bin/env bash
set -euo pipefail

hook=$1
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

noqa='# noqa: CODE  # reason'
ruff_noqa='# ruff: noqa: CODE  # reason'
pyright_ignore='# pyright: ignore[rule]  # reason'
unreadable='file-reads-as-python: make it a file that Python can read as source, or leave it out with excludes on the hook; python3 says:'

source_file() {
  local name=$1
  shift
  printf '%s\n' "$@" >"$tmp/$name"
}

bare_at() {
  echo "error: $1:$2: reason-follows-suppression: say why in a second comment after the suppression, in the form $3"
}

expect() {
  local label=$1 want_status=$2 want_output=$3 status=0 output
  shift 3
  output=$(cd "$tmp" && env -i "$hook" "$@" 2>&1) || status=$?
  if [[ $status == "$want_status" && $output == "$want_output" ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label: expected exit $want_status and '$want_output', got exit $status and:" && echo "  ${output//$'\n'/$'\n'  }"
    failures=$((failures + 1))
  fi
}

# Python words what follows the type of its exception, and an update of the
# pinned python3 may reword it, so no case holds those words.
expect_unreadable() {
  local label=$1 says=$2 rest=$3 status=0 output
  shift 3
  output=$(cd "$tmp" && env -i "$hook" "$@" 2>&1) || status=$?
  if [[ $status == 1 && $output =~ ^"$says"[^$'\n']*"$rest"$ ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label: expected exit 1 and '$says', then the words of python3 to the end of that line, then '$rest', got exit $status and:" && echo "  ${output//$'\n'/$'\n'  }"
    failures=$((failures + 1))
  fi
}

expect_bare() {
  local label=$1 form=$2 line=$3
  source_file case.py "$line"
  expect "$label" 1 "$(bare_at case.py 1 "$form")" case.py
}

expect_passes() {
  local label=$1
  shift
  source_file case.py "$@"
  expect "$label" 0 "" case.py
}

expect_bare "a noqa that no reason follows" "$noqa" 'limit = 3  # noqa: PLR2004'
expect_passes "a noqa with its reason" 'limit = 3  # noqa: PLR2004  # reason'
expect_bare "a ruff: noqa that no reason follows" "$ruff_noqa" '# ruff: noqa: PLR2004'
expect_passes "a ruff: noqa with its reason" '# ruff: noqa: PLR2004  # reason'
expect_bare "a pyright: ignore that no reason follows" "$pyright_ignore" 'value: int = load()  # pyright: ignore[reportAny]'
expect_passes "a pyright: ignore with its reason" 'value: int = load()  # pyright: ignore[reportAny]  # reason'

# The other spellings that ruff 0.16.3 and basedpyright 1.39.8 read as a
# suppression in force, by one run of each tool on a file with a finding.
while IFS= read -r comment; do
  expect_bare "what ruff reads behind code as a noqa fails without a reason: $comment" "$noqa" "limit = 3  $comment"
done <<'EOF'
#noqa: PLR2004
# noqa:PLR2004
#noqa:PLR2004
# NOQA: PLR2004
# NoQA: PLR2004
# noqa : PLR2004
# noqa PLR2004
# noqa
# noqa: PLR2004, E501
# noqa: PLR2004,E501
# noqa: PLR2004 E501
# noqa: PLR2004 reason without a hash
# noqa: PLR2004 - reason
# reason first  # noqa: PLR2004
# reason first # noqa: PLR2004
# noqa:  PLR2004
#  noqa: PLR2004
# type: ignore  # noqa: PLR2004
EOF
while IFS= read -r comment; do
  expect_bare "what ruff reads on a line of its own as a ruff: noqa fails without a reason: $comment" "$ruff_noqa" "$comment"
done <<'EOF'
#ruff: noqa: PLR2004
# ruff:noqa: PLR2004
# ruff: noqa:PLR2004
#ruff:noqa:PLR2004
# ruff: NOQA: PLR2004
# ruff : noqa: PLR2004
# ruff: noqa
# ruff: noqa PLR2004
# ruff: noqa: PLR2004, E501
# ruff: noqa: PLR2004 reason without a hash
# reason first  # ruff: noqa: PLR2004
EOF
while IFS= read -r comment; do
  expect_bare "what basedpyright reads as a pyright: ignore fails without a reason: $comment" "$pyright_ignore" "value: int = load()  $comment"
done <<'EOF'
#pyright: ignore[reportAny]
# pyright:ignore[reportAny]
#pyright:ignore[reportAny]
# pyright: ignore [reportAny]
# pyright: ignore
# pyright: ignore[]
# pyright: ignore[reportAny, reportUnusedCallResult]
# pyright: ignore[reportAny,reportUnusedCallResult]
# pyright: ignore[reportAny] reason without a hash
# reason first  # pyright: ignore[reportAny]
# noqa: PLR2004  # pyright: ignore[reportAny]
EOF
while IFS= read -r line; do
  expect_passes "what the tools read as a suppression passes with a reason: $line" "$line"
done <<'EOF'
limit = 3  # noqa: PLR2004 # reason
limit = 3  # noqa: PLR2004# reason
# ruff: noqa: PLR2004 # reason
value: int = load()  # pyright: ignore[reportAny] # reason
value: int = load()  # pyright: ignore[reportAny]# reason
EOF

expect_bare "a second comment that holds only a space" "$noqa" 'limit = 3  # noqa: PLR2004  # '

expect_passes "a suppression written in a string" 'text = "# noqa: PLR2004"' 'other = "# pyright: ignore[reportAny]"'
expect_passes "a suppression written in a docstring" '"""Explain.' '' '    limit = 3  # noqa: PLR2004' '"""'
expect_passes "a comment that names a suppression after other words" \
  'limit = 3  # reason first noqa: PLR2004' \
  'value: int = load()  # reason first pyright: ignore[reportAny]'
expect_passes "a pyright comment that silences nothing" '# pyright: strict'

source_file clean.py 'limit = 3'
source_file third.py '"""Limits."""' '' 'limit = 3  # noqa: PLR2004'
expect_unreadable "each file that fails, among files that pass: one that is missing, and the line of a suppression" \
  "error: missing.py: $unreadable FileNotFoundError:" $'\n'"$(bare_at third.py 3 "$noqa")" clean.py missing.py third.py

source_file open-string.py 'text = """never closed'
expect_unreadable "a file with a string that never closes" \
  "error: open-string.py: $unreadable TokenError:" "" open-string.py
source_file wrong-indent.py 'if limit:' '        limit = 3' '    limit = 4'
expect_unreadable "a file with an indent that matches no block" \
  "error: wrong-indent.py: $unreadable IndentationError:" "" wrong-indent.py
printf 'a = 1\nb = 2\nc = 3\nd = "\xff"\n' >"$tmp/not-utf-8.py"
expect_unreadable "a file with a byte that is no UTF-8" \
  "error: not-utf-8.py: $unreadable UnicodeDecodeError:" "" not-utf-8.py

if ((failures > 0)); then
  echo "test-suppression-reasons: $failures failure(s)" >&2
  exit 1
fi
echo "test-suppression-reasons: ok"

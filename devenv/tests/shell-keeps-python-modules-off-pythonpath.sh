#!/usr/bin/env bash
set -euo pipefail

usage="usage: shell-keeps-python-modules-off-pythonpath.sh <devenv> <checkout>"
devenv=${1:?$usage}
checkout=${2:?$usage}
standard_library_module=json
hook_tool_modules=(yaml ruamel.yaml yamllint pathspec pre_commit_hooks)
failures=0

check() {
  local label=$1 verdict=$2 output=$3
  if [[ $verdict == ok ]]; then
    echo "ok: $label"
  else
    echo "FAIL: $label"
    echo "  the output:" && echo "    ${output//$'\n'/$'\n'    }"
    failures=$((failures + 1))
  fi
}

in_the_shell=$(
  cat <<'EOF'
echo "probe starts"
IFS=: read -ra entries <<<"${PYTHONPATH-}"
for entry in "${entries[@]}"; do
  echo "entry: $entry"
done
for module in "$@"; do
  if python3 -c "import $module"; then
    echo "importable: $module"
  fi
done
echo "probe ends"
EOF
)

# A shell that sets no PYTHONPATH keeps the caller's, whose entries would
# then count as the shell's own.
status=0
output=$(
  cd "$checkout" && env -u PYTHONPATH \
    "$devenv" shell -- bash -c "$in_the_shell" probe "$standard_library_module" "${hook_tool_modules[@]}" 2>&1
) || status=$?
probe=$(sed -n '/^probe starts$/,/^probe ends$/p' <<<"$output")
hook_tool_imports=$(grep '^importable: ' <<<"$probe" | grep -vx "importable: $standard_library_module" || true)

if ((status == 0)) && grep -qx 'probe ends' <<<"$probe"; then
  check "the shell is entered" ok "$output"
else
  check "the shell is entered: it exited $status" fail "$output"
fi
if grep -qx "importable: $standard_library_module" <<<"$probe"; then
  check "python3 of the shell imports a module of the standard library" ok "$probe"
else
  check "python3 of the shell imports a module of the standard library" fail "$probe"
fi
if ! grep -q '^entry: .*/site-packages$' <<<"$probe"; then
  check "PYTHONPATH holds no site-packages" ok "$probe"
else
  check "PYTHONPATH holds no site-packages" fail "$probe"
fi
if [[ -z $hook_tool_imports ]]; then
  check "python3 of the shell imports no module of a hook tool" ok "$probe"
else
  check "python3 of the shell imports no module of a hook tool" fail "$probe"
fi

if ((failures > 0)); then
  echo "test-shell-keeps-python-modules-off-pythonpath: $failures failure(s)" >&2
  exit 1
fi
echo "test-shell-keeps-python-modules-off-pythonpath: ok"

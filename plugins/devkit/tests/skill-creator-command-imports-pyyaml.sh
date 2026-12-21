#!/usr/bin/env bash
set -euo pipefail

usage="usage: skill-creator-command-imports-pyyaml.sh <nix-shell of the machine> <nix configuration that pins nixpkgs> <checkout>"
nix_shell_of_the_machine=${1:?$usage}
nix_configuration_that_pins_nixpkgs=${2:?$usage}
checkout=${3:?$usage}
pages_that_give_the_command=(
  plugins/devkit/skills/add-skill/references/create.md
  catalog/skill-creator.md
)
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

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/nix-shell-alone" "$scratch/home/.config"
ln -s "$nix_shell_of_the_machine" "$scratch/nix-shell-alone/nix-shell"
ln -s "$nix_configuration_that_pins_nixpkgs" "$scratch/home/.config/nix"

# A Lyngon shell exports dontAddPythonPath, and with it the python3 of
# `nix-shell -p python3 python3Packages.pyyaml` imports no yaml.
in_a_lyngon_shell_without_python_and_without_a_nix_path() {
  env -i HOME="$scratch/home" PATH="$scratch/nix-shell-alone" dontAddPythonPath=1 "$@"
}

for page in "${pages_that_give_the_command[@]}"; do
  mapfile -t commands < <(grep '^[[:space:]]*nix-shell ' "$checkout/$page")
  if ((${#commands[@]} != 1)); then
    check "$page gives the command on one line that starts with nix-shell: it has ${#commands[@]} such lines" fail "$(printf '%s\n' "${commands[@]}")"
    continue
  fi
  status=0
  output=$(
    in_a_lyngon_shell_without_python_and_without_a_nix_path \
      "$BASH" -c "${commands[0]} --run \"python3 -c 'import yaml'\"" 2>&1
  ) || status=$?
  if ((status == 0)); then
    check "python3 imports yaml in the shell of the command that $page gives" ok "$output"
  else
    check "python3 imports yaml in the shell of the command that $page gives: it exited $status" fail "$output"
  fi
done

if ((failures > 0)); then
  echo "test-skill-creator-command-imports-pyyaml: $failures failure(s)" >&2
  exit 1
fi
echo "test-skill-creator-command-imports-pyyaml: ok"

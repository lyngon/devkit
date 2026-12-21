#!/usr/bin/env bash
set -euo pipefail

devenv=$1
devenv_lock=$2
baseline_directory=$3
reference=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/skills/init/references/devenv.md
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE DEVENV_NO_AI_AGENT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 PREK_HOME="$tmp/prek"
export CLAUDECODE=1
repo=$tmp/repo
failures=0

template_under() {
  awk -v heading="$1" -v language="$2" '
    $0 == heading { found = 1; next }
    found && $0 == "```" language { inside = 1; next }
    inside && $0 == "```" { exit }
    inside { print }
    END {
      if (!inside) {
        print "FAIL: " FILENAME " holds no " language " template under the heading " heading >"/dev/stderr"
        exit 1
      }
    }' "$reference"
}

expect() {
  local label=$1 pattern=$2
  if grep -qE -- "$pattern" <<<"$output"; then
    echo "ok: $label"
  else
    echo "FAIL: $label: no line matches '$pattern'"
    failures=$((failures + 1))
  fi
}

mkdir "$tmp/lyngon"
cp -R "$baseline_directory" "$tmp/lyngon/devenv"

git init -q -b main "$repo"
cat >"$repo/devenv.yaml" <<EOF
inputs:
  nixpkgs:
    url: github:cachix/devenv-nixpkgs/rolling
  git-hooks:
    url: github:cachix/git-hooks.nix
    inputs:
      nixpkgs:
        follows: nixpkgs
  lyngon:
    url: path:$tmp/lyngon
    flake: false
imports:
  - lyngon/devenv
EOF
cp "$devenv_lock" "$repo/devenv.lock"
printf '%s\n' '.devenv*' .pre-commit-config.yaml >"$repo/.gitignore"

template_under '### Python: ruff.toml' toml >"$repo/ruff.toml"
{
  cat <<'EOF'
{ ... }:
{
  lyngon.enable = true;

  git-hooks.hooks.validate-documents.enable = false;

EOF
  template_under '### devenv.nix' nix | sed -n '/^  git-hooks\.hooks = {$/,/^  };$/p'
  echo '}'
} >"$repo/devenv.nix"

mkdir -p "$repo/src/fixture"
echo '"""Stand in for the first module of a repository."""' >"$repo/src/fixture/__init__.py"
git -C "$repo" add --all

status=0
output=$(cd "$repo" && "$devenv" test 2>&1) || status=$?

if ((status == 0)); then
  echo "ok: the full check of a repository with the Python templates exits 0"
else
  echo "FAIL: the full check of a repository with the Python templates exits 0: it exited $status"
  failures=$((failures + 1))
fi
expect "ruff passed the module under the ruff.toml of the reference" 'ruff\.+Passed'
expect "typos passed the ruff.toml of the reference" 'typos\.+Passed'

if ((failures > 0)); then
  echo "the output of the full check:" && echo "  ${output//$'\n'/$'\n'  }"
  echo "test-python-templates-pass-the-full-check: $failures failure(s)" >&2
  exit 1
fi
echo "test-python-templates-pass-the-full-check: ok"

#!/usr/bin/env bash
set -euo pipefail

tree=$(cd "${CLAUDE_PROJECT_DIR:-$PWD}" && pwd -P)
while [[ -n $tree ]] && ! [[ -e $tree/.git && -f $tree/devenv.nix ]]; do
  tree=${tree%/*}
done
[[ -n $tree ]] || exit 0

script_tools=(
  python3 "No Python hook of a plugin runs, and Claude Code goes on as if it did not exist, the build plugin's guard on OpenTofu commands that write included." ""
  shfmt "" "No hook can parse a shell command without shfmt, so the build plugin's guard on OpenTofu commands refuses each one that names tofu."
  pygmentize "" "No hook can tell comments from code without pygmentize, so the build plugin's guard on the comment auditor refuses each edit it makes inside a repository."
  git "Without git, the repo plugin's session-start hook does not fetch origin, does not say when a branch is behind or its upstream is gone, does not make git ignore .claude/worktrees/, and deletes no local branch whose changes are already in the default branch of origin." "The build plugin's hook on the status marker cannot show without git that the checkout holds nothing that origin lacks, so it sends back each message that ends with Session complete."
  cat "Without cat, the repo plugin's session-start hook does nothing, its hook that exports the devenv environment sets up neither that environment nor an agent identity for Bash commands, and the conventions plugin's hook does not tell the session to invoke the conventions skills." ""
  grep "Without grep, the repo plugin's session-start hook does not tell the session that the repository follows the Lyngon structure, and its hook that exports the devenv environment does not export it through direnv where direnv has allowed .envrc." ""
  find "Without find, the repo plugin's hook that exports the devenv environment sets up neither that environment nor an agent identity for Bash commands, and after a resume its session-start hook does not say at the first prompt when a branch is behind or that the repository follows the Lyngon structure." ""
  sed "Without sed, the repo plugin's hook that exports the devenv environment does not tell the session when a devenv evaluation fails in a working tree that it evaluated before, and does not wait for a devenv file to change before it evaluates there again." ""
)

on_the_path() {
  command -v "$1" >/dev/null
}

missing=()
effects=""
for ((row = 0; row < ${#script_tools[@]}; row += 3)); do
  tool=${script_tools[row]}
  without_it=${script_tools[row + 1]}
  python_hooks_without_it=${script_tools[row + 2]}
  ! on_the_path "$tool" || continue
  missing+=("$tool")
  effects+=${without_it:+ $without_it}
  ! on_the_path python3 || effects+=${python_hooks_without_it:+ $python_hooks_without_it}
done
((${#missing[@]} > 0)) || exit 0

last=$((${#missing[@]} - 1))
if ((last == 0)); then
  names="${missing[0]} is"
else
  printf -v names '%s, ' "${missing[@]:0:last}"
  names="${names%, } and ${missing[last]} are"
fi
cause="$names missing from the PATH that Claude Code gives its hooks. That is the PATH the session started with, which lacks the repository's devenv environment, and the environment that Bash commands get never reaches a hook."
remedy="A session started from a shell where the repository's devenv environment is loaded runs them. In VS Code, close the window and open the repository with code . from such a shell, because the Claude Code extension keeps the first PATH it reads in a window."

printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' \
  "$cause$effects $remedy" \
  "$cause$effects Tell the operator in your first reply. $remedy"

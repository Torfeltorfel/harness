#!/usr/bin/env bash
# Stop hook: typecheck, lint and the tests related to this branch's changes must pass
# before Claude reports done. A failure is returned as JSON {"decision":"block"}, which
# keeps Claude working and shows it the output. After MAX_RETRIES blocks in a row it
# lets Claude stop, so a check Claude can't fix doesn't loop forever.
command -v jq >/dev/null || { echo "check-before-stop: jq not found, check skipped" >&2; exit 1; }
MAX_RETRIES=3

input=$(cat)
session=$(jq -r '.session_id // "default"' <<<"$input")
counter="${TMPDIR:-/tmp}/check-before-stop-$session"

# Work in the tree Claude is in: `cwd` follows Claude into a worktree, $CLAUDE_PROJECT_DIR doesn't.
dir=$(jq -r '.cwd // empty' <<<"$input")
root=$(git -C "${dir:-$CLAUDE_PROJECT_DIR}" rev-parse --show-toplevel 2>/dev/null) || root=$CLAUDE_PROJECT_DIR
cd "$root" || exit 0

# Files changed on this branch (committed or not) plus untracked ones.
default=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || echo main)
base=$(git merge-base HEAD "$default" 2>/dev/null || git rev-parse HEAD)
changed=$( { git diff --name-only --diff-filter=d "$base"; git ls-files --others --exclude-standard; } | sort -u)

# --- Adapt to the project (/setup:hooks does this) ---
if output=$( {
  npm run -s typecheck &&
  npm run -s lint &&
  { [ -z "$changed" ] || printf '%s\n' "$changed" | tr '\n' '\0' | xargs -0 npx vitest related --run --passWithNoTests; }
} 2>&1 ); then
  rm -f "$counter"
  exit 0
fi
# ------------------------------------------------------

tries=$(( $(cat "$counter" 2>/dev/null || echo 0) + 1 ))
if [ "$tries" -gt "$MAX_RETRIES" ]; then
  rm -f "$counter"
  jq -n --arg n "$MAX_RETRIES" '{systemMessage: "check-before-stop: checks still fail after \($n) tries. Claude stopped anyway; run them yourself."}'
  exit 0
fi
echo "$tries" > "$counter"

jq -n --arg out "$(printf '%s\n' "$output" | tail -n 150)" --arg n "$tries/$MAX_RETRIES" \
  '{decision: "block", reason: ("Checks failed (try \($n)). Fix them before you report done. If you cannot, tell the user what fails and why.\n\n" + $out)}'
exit 0

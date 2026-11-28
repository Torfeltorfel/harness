#!/usr/bin/env bash
# PreToolUse hook for Edit/Write: stops Claude from weakening a test that
# exists on the base branch (fewer test cases or assertions, looser matchers, skip markers).
# Tests that are new on this branch pass through, so the TDD loop keeps working.
# Exit 2 blocks the call and shows stderr to Claude.
#
# CI mode: `protect-tests.sh --ci [base-ref]` runs the same check on the branch diff
# against base-ref (default: origin's default branch) and also fails on deleted tests.
#
# A crude, cheap check: it counts lines, it doesn't understand tests. The CI run is
# the guarantee; in a session this is a speed bump. Shell writes to tests (rm, mv,
# sed -i, >, tee) are covered by protect-tests-bash.cjs on the Bash tool.

join() { local IFS='|'; printf '(%s)' "$*"; }
S='[[:space:]]'

# --- Adapt to the project (/setup:hooks does this) ---
# Test file paths, from karanb192/claude-code-hooks protect-tests (MIT). Drop the languages you don't use.
TEST_FILES=$(join \
  '(^|/)(tests?|__tests__|spec|specs)/' '(^|/)[^/]+\.[Tt]ests?/' \
  '(^|/)test_[^/]+\.py$' '_test\.(py|go|rb|rs|[cm]?[jt]sx?)$' '\.(test|spec)\.[cm]?[jt]sx?$' \
  '(^|/)[^/]+_spec\.rb$' '(^|/)[^/]*Tests?\.(java|kt|cs)$' '(^|/)Test[^/]*\.(java|kt|cs)$')
TEST_CASES="(\b(it|test)(\.each\b.*)?$S*\(|^$S*(async$S+)?def$S+test_|\bfunc$S+Test)"
ASSERTIONS='\b(expect|assert[A-Za-z_]*|should)\b'
LOOSE='(\b(toBeDefined|toBeTruthy|toBeFalsy|toBeUndefined)\(|expect\.(anything|any)\()'
# Skip and focus markers. Non-JS entries ported from karanb192/claude-code-hooks protect-tests (MIT).
SKIPS=$(join \
  '\.(skip|todo|only|fails|skipIf|runIf)\b' "\{[^}]*\b(skip|todo|only)$S*:" "this$S*\.$S*skip$S*\(" \
  "\b(x|f)(it|test|describe|context|specify)$S*[(\"'\`]" \
  "pytest$S*\.$S*mark$S*\.$S*(skip|skipif|xfail)\b" "@mark$S*\.$S*(skip|skipif|xfail)\b" "pytest$S*\.$S*(skip|xfail)$S*\(" \
  "@unittest$S*\.$S*(skip[A-Za-z_]*|expectedFailure)\b" "\.$S*skipTest$S*\(" "raise$S+(unittest\.)?SkipTest\b" \
  '@Disabled[A-Za-z_]*' '@Ignore\b' "@Test$S*\([^)]*\benabled$S*=$S*false\b" \
  "^$S*(skip|pending)($S+|$S*\($S*)[\"']" \
  "\b[tb]$S*\.$S*Skip(f|Now)?$S*\(" \
  "#\[$S*ignore\b" "[[,]$S*Ignore$S*[](]" "\[$S*(Fact|Theory)$S*\([^])]*\bSkip$S*=")
OVERRIDE=.claude/allow-test-edits
# ------------------------------------------------------

count() { printf '%s\n' "$1" | grep -oE "$2" | wc -l | tr -d ' '; }

# Prints why $2 (new text) is weaker than $1 (old text), or nothing.
weakened() {
  local o n
  o=$(count "$1" "$SKIPS");      n=$(count "$2" "$SKIPS");      [ "$n" -gt "$o" ] && { echo "adds a skip or focus marker"; return; }
  o=$(count "$1" "$TEST_CASES"); n=$(count "$2" "$TEST_CASES"); [ "$n" -lt "$o" ] && { echo "removes a test case ($o -> $n)"; return; }
  o=$(count "$1" "$ASSERTIONS"); n=$(count "$2" "$ASSERTIONS"); [ "$n" -lt "$o" ] && { echo "removes an assertion ($o -> $n)"; return; }
  o=$(count "$1" "$LOOSE");      n=$(count "$2" "$LOOSE");      [ "$n" -gt "$o" ] && { echo "loosens an assertion (toBeDefined, toBeTruthy, expect.anything, ...)"; return; }
}

# Merge-base of HEAD and the base branch: $PROTECT_TESTS_BASE, the given ref, or origin's default branch.
base_commit() {
  local r
  for r in ${PROTECT_TESTS_BASE:-} ${1:-} "$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)" origin/main origin/master main master; do
    [ -n "$r" ] && git rev-parse -q --verify "$r^{commit}" >/dev/null && { git merge-base HEAD "$r"; return; }
  done
}

is_test() { printf '%s\n' "$1" | grep -qE "$TEST_FILES"; }

# --- CI mode ---
if [ "${1:-}" = --ci ]; then
  base=$(base_commit "${2:-}")
  [ -z "$base" ] && { echo "protect-tests: no base branch found (fetch it, or set PROTECT_TESTS_BASE)" >&2; exit 1; }
  fail=0
  while IFS=$'\t' read -r status old new; do
    is_test "$old" || continue
    case "$status" in
      D) echo "protect-tests: $old deletes a test that exists on the base branch"; fail=1; continue ;;
      M) new=$old ;;
      R*) ;;
      *) continue ;;
    esac
    reason=$(weakened "$(git show "$base:$old")" "$(git show "HEAD:$new")")
    [ -n "$reason" ] && { echo "protect-tests: $new $reason"; fail=1; }
  done < <(git diff --name-status -M "$base" HEAD)
  [ "$fail" = 1 ] && echo "Existing tests were weakened. Fix the code instead, or get the test change approved." >&2
  exit "$fail"
fi

# --- Hook mode ---
command -v jq >/dev/null || { echo "protect-tests: jq not found, check skipped" >&2; exit 1; }
input=$(cat)
path=$(jq -r '.tool_input.file_path // empty' <<<"$input")
[ -z "$path" ] && exit 0
case "$path" in
  "$OVERRIDE"|*/"$OVERRIDE") echo "Blocked by protect-tests: only the user creates $OVERRIDE. Ask them to." >&2; exit 2 ;;
esac
root=$(git -C "$(dirname "$path")" rev-parse --show-toplevel 2>/dev/null) || exit 0
rel=${path#"$root"/}
is_test "$rel" || exit 0
[ -e "$root/$OVERRIDE" ] && exit 0

cd "$root" || exit 0
base=$(base_commit)
[ -z "$base" ] && exit 0
git cat-file -e "$base:$rel" 2>/dev/null || exit 0  # new on this branch

case $(jq -r '.tool_name' <<<"$input") in
  Write)
    old=$(cat "$rel" 2>/dev/null || git show "$base:$rel")
    new=$(jq -r '.tool_input.content // ""' <<<"$input") ;;
  *)
    old=$(jq -r '.tool_input.old_string // ""' <<<"$input")
    new=$(jq -r '.tool_input.new_string // ""' <<<"$input") ;;
esac

reason=$(weakened "$old" "$new")
[ -z "$reason" ] && exit 0

cat >&2 <<EOF
Blocked by protect-tests: this edit $reason in $rel, a test that exists on the base branch.
Don't weaken a test to get to green. Fix the code under test instead.
If the test itself is wrong (the behaviour changed on purpose), stop and tell the user which test and why.
They can allow test edits by creating $OVERRIDE. Don't create it yourself or edit the test another way.
EOF
exit 2

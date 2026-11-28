# Protect existing tests

Stops an agent from getting a red suite green by weakening a test that exists on the base branch. It's an optional entry in [`guardrails.md`](../guardrails.md), not one of the standard `/setup:hooks`: it costs false positives on honest test refactors and an override step, so judge it for the project's stage.

Three parts, from cheapest to strongest. Pick per project:

| Part | Where | Catches |
|---|---|---|
| [`protect-tests.sh`](protect-tests.sh) | Claude Code `PreToolUse` on `Edit\|Write` | fewer test cases or assertions, looser matchers (`toBeDefined`, `expect.anything`, ...), new skip or focus markers |
| [`protect-tests-bash.cjs`](protect-tests-bash.cjs) | Claude Code `PreToolUse` on `Bash` | `rm`/`git rm`/`find -delete` of tests, `mv` to `/tmp` or a disabled name, skip markers via `sed -i`, `perl -pi`, `>`, `tee` |
| `protect-tests.sh --ci` | CI on every PR | the same counts over the whole branch diff, plus deleted tests |

The hooks are a speed bump: an agent can still write a file another way. The CI check is the guarantee. Back it with the test lint rules in [`lintRules.md`](../lintRules.md#tests-disabled-focused-and-empty-tests).

## Behaviour

- **Base branch:** the merge-base with origin's default branch (`PROTECT_TESTS_BASE` overrides). A test that doesn't exist there is new and passes through, so the TDD loop keeps working, including tests added earlier on an `implement-spec` integration branch.
- **Block message:** tells the agent to fix the code, or stop and tell the user which test is wrong and why.
- **Override:** when a behaviour change needs an existing test changed, the user creates `.claude/allow-test-edits` and deletes it afterwards. The hook blocks the agent from creating it. In CI, a `test-change-approved` PR label skips the job.
- **Limits:** `protect-tests.sh` counts lines, so `toBe(3)` → `toBeGreaterThan(0)` gets through. `protect-tests-bash.cjs` doesn't exempt tests that are new on the branch.

## Install

1. Copy the files you picked to `.claude/hooks/` and `chmod +x` them (raw files: `https://raw.githubusercontent.com/Torfeltorfel/harness/main/setup/protect-tests/<file>`). Keep `LICENSE-karanb192` next to `protect-tests-bash.cjs`.
2. **Adapt `protect-tests.sh`.** `TEST_FILES` and `SKIPS` cover JS/TS, Python, Go, Ruby, Rust, Java/Kotlin and .NET; `TEST_CASES`, `ASSERTIONS` and `LOOSE` cover only JS/TS and Python. Fit them to the project's test file names, runner and assertion style, and remove the languages it doesn't use.
3. **Wire the hooks** into `.claude/settings.json`, next to the standard ones:

   ```json
   {
     "hooks": {
       "PreToolUse": [
         { "matcher": "Edit|Write", "hooks": [{ "type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/protect-tests.sh" }] },
         { "matcher": "Bash", "hooks": [{ "type": "command", "command": "node \"$CLAUDE_PROJECT_DIR\"/.claude/hooks/protect-tests-bash.cjs" }] }
       ]
     }
   }
   ```

   `protect-tests.sh` needs `jq`; `protect-tests-bash.cjs` needs Node. Leave the Bash part out if the project has no Node, and say so. Keep the `.cjs` extension: as `.js` it crashes in a `"type": "module"` project and lets every call through.
4. Add `.claude/allow-test-edits` to `.gitignore`.
5. **CI:** a job that checks out with `fetch-depth: 0` and runs `.claude/hooks/protect-tests.sh --ci origin/${{ github.base_ref }}`, skipped when the PR has the `test-change-approved` label.
6. **Self-test.** Pick a test file that exists on the base branch:
   - an `Edit` removing one assertion exits 2, one adding an assertion exits 0;
   - `{"tool_name":"Bash","tool_input":{"command":"rm <that file>"},"cwd":"<repo>"}` piped into `protect-tests-bash.cjs` returns `"permissionDecision":"deny"`;
   - `protect-tests.sh --ci` on a branch that deletes an assertion exits 1.

Done when every self-test passes. Report the test patterns you chose and which parts you left out.

## Credits

`protect-tests-bash.cjs` is vendored unchanged from [karanb192/claude-code-hooks](https://github.com/karanb192/claude-code-hooks/tree/main/plugins/protect-tests) (MIT, see [`LICENSE-karanb192`](LICENSE-karanb192); pinned commit in its header). The test-path patterns and non-JS skip markers in `protect-tests.sh` are ported from it.

---
name: hooks
description: "Install the standard Claude Code hooks into this project: safety hooks as-is, quality hooks adapted to the project's toolchain."
disable-model-invocation: true
---

# Hooks

Installs the standard hooks into the project's committed `.claude/settings.json`, so every project gets them without a decision. No verdict table here: these always go in.

The templates live next to this file:
- [`templates/hooks/`](templates/hooks/): hook scripts.
- [`templates/settings-hooks.json`](templates/settings-hooks.json): the `hooks` block that wires them up.

## Safety hooks (copy as-is)

- `guard-bash.sh` blocks `rm -r` on `/`, `~`, `$HOME` or `..`, and force-pushes to `main`/`master`.
- `protect-env.sh` blocks reading or editing `.env` and `.env.*`, but allows `.env.example`, `.env.sample` and `.env.template`.
- `protect-tests.sh` blocks an edit that weakens a test that exists on the base branch: fewer test cases or assertions, a looser matcher (`toBeDefined`, `expect.anything`, ...) or a new skip or focus marker. Tests that are new on the branch pass through, so the TDD loop keeps working. The base is the merge-base with origin's default branch, so tests added earlier on an `implement-spec` integration branch count as new.

- `protect-tests-bash.cjs` covers the shell side of the same rule: deleting a test (`rm`, `git rm`, `find -delete`, `mv` to `/tmp`), renaming it to a name the runner skips, or adding a skip marker with `sed -i`, `perl -pi`, `>` or `tee`. It is vendored unchanged from [karanb192/claude-code-hooks](https://github.com/karanb192/claude-code-hooks/tree/main/plugins/protect-tests) (MIT, pinned commit in its header; keep `LICENSE-karanb192` next to it). It needs Node. Unlike `protect-tests.sh` it doesn't exempt tests that are new on the branch. Leave it out if the project has no Node, and say so.

Copy the scripts (and `LICENSE-karanb192`) to `.claude/hooks/` and `chmod +x` them. They need `jq`. If `jq` is missing, say so; the hooks then skip their check and print a warning.

`protect-tests.sh` needs two adaptations:
- **Patterns.** The variables at the top of the script assume JS/TS (Vitest, Jest) and Python. `TEST_FILES` and `SKIPS` already cover JS/TS, Python, Go, Ruby, Rust, Java/Kotlin and .NET; `TEST_CASES`, `ASSERTIONS` and `LOOSE` cover only JS/TS and Python. Fit them to the project's test file names, runner and assertion style, and remove the languages it doesn't use.
- **Override.** When a behaviour change needs an existing test changed, the user creates `.claude/allow-test-edits` and deletes it afterwards; the hook blocks Claude from creating it. Add `.claude/allow-test-edits` to `.gitignore`.

It counts lines, so it misses subtler loosening, and a determined agent can still write the file another way (a script, NotebookEdit). The guarantee is the same check in CI: `protect-tests.sh --ci origin/main` fails on a weakened or deleted test in the branch diff. Point to the "Protect existing tests" entry in [`setup/guardrails.md`](https://github.com/Torfeltorfel/harness/blob/main/setup/guardrails.md).

## Quality hooks (adapt)

The template assumes Prettier and npm scripts named `typecheck` and `lint`. Read the project and change the commands to fit it:
- **Format on edit** (`PostToolUse`): the project's formatter on the edited file (e.g. `biome format --write`, `ruff format`). Never fails the edit.
- **Check before stopping** (`Stop`, `check-before-stop.sh`): the project's typecheck and lint commands, then the tests related to the files changed on the branch, so Claude can't report done on a red suite. The template uses `vitest related --run`; for Jest use `jest --findRelatedTests --passWithNoTests`, and for runners without a related mode run the full suite only if it takes a few seconds, else leave tests out. If a check fails, the script returns `{"decision":"block"}` with the last 150 lines of output, so Claude keeps working and sees the errors. After `MAX_RETRIES` (3) blocks in a row it lets Claude stop and warns the user, so an unfixable check can't loop. It runs in the tree Claude is in (the input's `cwd`), so worktrees are checked, not the main checkout. Set the `timeout` in `settings-hooks.json` (300 s) to fit the checks: a Stop hook that times out lets Claude stop.

If the project has no formatter, typechecker, linter or test runner yet, leave that part out, and point to `/engineering:wayfinder https://github.com/Torfeltorfel/harness/blob/main/setup/guardrails.md` to add the tool.

## Install

1. Merge the `hooks` block into `.claude/settings.json`. Keep existing hooks and other keys. Don't add a hook twice if it's already there.
2. Test each hook once: pipe a sample JSON input into each script (e.g. `{"tool_input":{"command":"rm -rf ~"}}` must exit 2), and run the Stop script on the current code. For `protect-tests.sh`, pick a test file that exists on the base branch and check that an `Edit` removing one assertion exits 2 and one adding an assertion exits 0. For `protect-tests-bash.cjs`, `rm <that test file>` must return `"permissionDecision":"deny"`. It is `.cjs` so it still runs in a `"type": "module"` project; don't rename it to `.js`, or it crashes and lets every call through.

Done when the hooks are in `.claude/settings.json` and every check passes. Report which quality and test commands you chose, the test patterns, and any hook you left out.

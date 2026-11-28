# Claude Code hooks for test protection: assumption check

Researched 2026-11-28 against the live Claude Code docs (`code.claude.com/docs/en/*`, current at CHANGELOG v2.1.332), the `anthropics/claude-code` repo, and the Vitest and Jest CLI docs. Subject: `plugins/setup/skills/hooks/templates/` (`hooks/protect-tests.sh`, `hooks/check-before-stop.sh`, `settings-hooks.json`) and `plugins/setup/skills/hooks/SKILL.md`.

## Summary

**Holds**
- PreToolUse stdin has `tool_name` and `tool_input`. Edit's fields are `file_path`, `old_string`, `new_string` and `replace_all`. Write's fields are `file_path` and `content`. `file_path` is always absolute for Write, Edit and Read (Q1).
- Exit 2 blocks a PreToolUse call and shows stderr to Claude. Any other non-zero exit is a non-blocking error. On Stop, exit 2 keeps Claude working and stderr becomes the reason (Q2).
- `stop_hook_active` is in the Stop input, and checking it is the documented loop guard (Q3).
- `$CLAUDE_PROJECT_DIR` is exported to hook processes (Q4).
- `vitest related --run --passWithNoTests`, `jest --findRelatedTests` and `jest --passWithNoTests` all exist as documented (Q7).

**Breaks or needs correcting**
- **MultiEdit is gone.** It isn't in the current tools reference or in the PreToolUse input docs. An open issue in the official repo says it was removed and that matchers naming it are silently dead. The `MultiEdit` branch in `protect-tests.sh` and the `MultiEdit` entries in `settings-hooks.json` (including the `protect-env.sh` matcher) are dead code (Q1).
- **`Edit|MultiEdit|Write` isn't evaluated as a regex.** A matcher that contains only letters, digits, `_`, `-`, spaces, `,` and `|` is a list of exact names. The result is the same as intended, but "regex" is the wrong mental model (Q4).
- **`$CLAUDE_PROJECT_DIR` doesn't follow worktrees.** If Claude enters a worktree, `CLAUDE_PROJECT_DIR` stays at the original root, while the input's `cwd` follows Claude. `check-before-stop.sh` does `cd "$CLAUDE_PROJECT_DIR"`, so it would typecheck, lint and test the main checkout, not the worktree Claude edited (Q4).
- **Exit-2 edge case on Stop.** If a Stop hook exits 2 with empty stdout and its stderr "says a file is missing, such as `No such file or directory`", Claude Code treats the run as a non-blocking error. Test or tsc output that contains that text could let Claude stop on a red suite (Q2).
- **The Stop timeout fails open.** A Stop command hook that times out (default 600 s) has its output discarded, and Claude stops. `onFailure` has no effect on Stop (Q6).

**Recommended changes**
1. Remove `MultiEdit` from `protect-tests.sh` (the `case` branch and the header comment), from both matchers in `settings-hooks.json`, and from `SKILL.md`.
2. In `check-before-stop.sh`, take the directory from the hook input instead of `$CLAUDE_PROJECT_DIR`. Read stdin once, then `dir=$(jq -r '.cwd' <<<"$input")` and `cd "$(git -C "$dir" rev-parse --show-toplevel)"`. Fall back to `$CLAUDE_PROJECT_DIR` if that fails.
3. In `check-before-stop.sh`, report failure as JSON on stdout with exit 0: `{"decision":"block","reason":"<trimmed output>"}`. This avoids the "file is missing" heuristic. Trim the output, for example with `tail -n 200`. The doc caps `additionalContext`, `systemMessage` and plain stdout at 10,000 characters. A cap on `reason` is unconfirmed.
4. Give the Stop hook an explicit `timeout` sized to the project's checks, and keep the related-tests mode so it stays well under that timeout.
5. Optional: add an `if` filter (for example `"Edit(**/*.test.*)"`) so the protect-tests script only spawns for test paths. Keep the script's own path check, because `if` is best-effort.
6. Optional: replace the `.claude/allow-test-edits` override with `permissionDecision: "ask"`. The user then approves the specific test edit in the permission prompt, and no file needs creating or cleaning up (Q5).
7. Don't add a `SubagentStop` copy of check-before-stop. Settings-level PreToolUse hooks already fire inside subagents, and the main agent's Stop runs the checks before it reports done (Q6).

## Q1. PreToolUse input fields, MultiEdit, absolute paths

- **Holds.** PreToolUse hooks receive `tool_name`, `tool_input` and `tool_use_id` in addition to the common fields. [hooks#pretooluse-input](https://code.claude.com/docs/en/hooks#pretooluse-input)
- **Holds.** Edit's `tool_input` is `file_path` (absolute path), `old_string`, `new_string` and `replace_all` (boolean). [hooks#pretooluse-input](https://code.claude.com/docs/en/hooks#pretooluse-input), "Edit" table
- **Holds.** Write's `tool_input` is `file_path` (absolute path) and `content`. [hooks#pretooluse-input](https://code.claude.com/docs/en/hooks#pretooluse-input), "Write" table
- **Holds, with a caveat.** "For the file tools `Write`, `Edit`, and `Read`, `tool_input.file_path` is always absolute". Claude Code expands `~` and relative paths before the hook runs. On Windows the path uses backslashes, so a check written with forward slashes never matches. The doc recommends normalising with `FILE_PATH="${FILE_PATH//\\//}"`. [hooks#pretooluse-input](https://code.claude.com/docs/en/hooks#pretooluse-input)
  - This matters for `protect-tests.sh` on Windows. `${path#"$root"/}` and the `TEST_FILES` regex assume `/`.
- **Breaks: MultiEdit no longer exists.**
  - The built-in tools table in the tools reference has no `MultiEdit`. It lists `Edit`, `Write` and `NotebookEdit` as the file-writing tools. [tools-reference](https://code.claude.com/docs/en/tools-reference), tools table
  - The PreToolUse docs list the tools they match ("`Bash`, `PowerShell`, `Edit`, `Write`, `Read`, ...") and document input schemas for Bash, PowerShell, Write, Edit, Read, Glob, Grep, WebFetch, WebSearch, Agent, AskUserQuestion and ExitPlanMode. None of these is MultiEdit. [hooks#pretooluse](https://code.claude.com/docs/en/hooks#pretooluse)
  - The hooks, hooks-guide, settings and tools-reference pages don't mention `MultiEdit` anywhere.
  - [anthropics/claude-code#102742](https://github.com/anthropics/claude-code/issues/102742) (open, filed 2026-10-16, user report on CLI 2.1.299) says: "`MultiEdit` was removed". It also says MultiEdit "still appears in the hook-matcher examples and is accepted in `settings.json` ... matchers. Those entries name a tool that can never fire".
  - CHANGELOG.md has no entry mentioning MultiEdit, so the version that removed it is **unconfirmed**.
- `replace_all` is ignored by the script. With `replace_all: true` the old and new counts both scale by the number of occurrences, so the comparison still points the right way. This is reasoning, not a documented fact.

## Q2. Exit code semantics (PreToolUse and Stop)

- **Holds.** Exit 0 means success, and Claude Code applies any JSON on stdout. Exit 2 is a blocking error. Any other code is a non-blocking error, and "the action goes ahead". [hooks#exit-code-output](https://code.claude.com/docs/en/hooks#exit-code-output)
- **Holds.** "Exit code 1 without valid JSON output is a non-blocking error ... If your hook is meant to enforce a policy, use `exit 2`." [hooks#other-exit-codes](https://code.claude.com/docs/en/hooks#other-exit-codes)
- **Holds.** On PreToolUse, exit 2 "Blocks the tool call". On Stop, it "Prevents Claude from stopping, continues the conversation". [hooks#exit-code-2-behavior-per-event](https://code.claude.com/docs/en/hooks#exit-code-2-behavior-per-event)
- **Holds.** The block message is the hook's stderr. Claude receives it "as the tool's error, prefixed with the event name, the tool name, and the hook's command". [hooks#exit-code-2](https://code.claude.com/docs/en/hooks#exit-code-2)
- **Holds.** On Stop, "A hook that blocks by exiting 2 routes the same way as `reason`: Claude receives the stderr message as the explanation for why it should continue." [hooks#stop-decision-control](https://code.claude.com/docs/en/hooks#stop-decision-control)
- **New caveat.** For `Stop`, `SubagentStop` and `TaskCompleted`, the doc says: "when your hook exits 2 with nothing on stdout and its stderr says a file is missing, such as `No such file or directory`, Claude Code treats the run as a non-blocking error". [hooks#exit-code-output](https://code.claude.com/docs/en/hooks#exit-code-output), "Some events have their own rules"
  - `check-before-stop.sh` sends all check output to stderr and exits 2. A failing run whose output contains that phrase could therefore let Claude stop.
  - How closely the text must match, and whether case matters, is **unconfirmed**.
  - The fix is to print a JSON `decision: "block"` to stdout (recommendation 3 above).
- The fallback `exit 1` when `jq` is missing is a non-blocking error, which is the intended "skip with a warning" behaviour. The user sees a `<hook name> hook error` notice on PreToolUse. [hooks#exit-code-output](https://code.claude.com/docs/en/hooks#exit-code-output)
- Since v2.1.295, `"onFailure": "block"` makes a crash, a timeout or an unexpected exit code block a PreToolUse call. [hooks#block-the-action-when-a-hook-fails](https://code.claude.com/docs/en/hooks#block-the-action-when-a-hook-fails); [CHANGELOG 2.1.295](https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md)
  - Adding it to `protect-tests.sh` would also block every edit when `jq` is missing (exit 1). Only add it if the script switches to exit 0 for "skipped".

## Q3. `stop_hook_active` loop guard

- **Holds.** Stop input includes `stop_hook_active`, which is "`true` when Claude Code is already continuing as a result of a stop hook. Check this value or process the transcript to avoid blocking on a condition that will never resolve." [hooks#stop-input](https://code.claude.com/docs/en/hooks#stop-input)
- **Holds.** The hooks guide shows the same pattern (`jq -r '.stop_hook_active'` = `true` → `exit 0`) as the fix for a Stop hook that loops. [hooks-guide#stop-hook-hits-the-block-cap](https://code.claude.com/docs/en/hooks-guide#stop-hook-hits-the-block-cap)
- **Additional safeguard.** Since v2.1.143, Claude Code ends the turn after 8 consecutive Stop-hook blocks with no tool call in between. `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` changes the cap, and `0` turns it off. [hooks#stop-input](https://code.claude.com/docs/en/hooks#stop-input); [env-vars](https://code.claude.com/docs/en/env-vars); [CHANGELOG 2.1.143](https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md)
- **Trade-off to be aware of.** With the guard as written, Claude gets exactly one retry. If the checks are still red on the next stop, the hook exits 0 and Claude can report done. Two other options are documented:
  - Drop the guard and rely on the 8-block cap. The count resets whenever Claude calls a tool, so it only ends genuinely stuck loops.
  - Keep the guard and accept one retry.
  Which one is better is a design choice. The docs support both.

## Q4. `$CLAUDE_PROJECT_DIR`, matcher syntax, tools the hook misses

- **Holds.** Shell form and exec form both export `CLAUDE_PROJECT_DIR`, `CLAUDE_PLUGIN_ROOT` and `CLAUDE_PLUGIN_DATA` as environment variables. [hooks#exec-form-and-shell-form](https://code.claude.com/docs/en/hooks#exec-form-and-shell-form)
  - `${CLAUDE_PROJECT_DIR}` is "the project root where the session started". [hooks#reference-scripts-by-path](https://code.claude.com/docs/en/hooks#reference-scripts-by-path)
  - In shell form, wrap each placeholder in double quotes, as `settings-hooks.json` does. [hooks#reference-scripts-by-path](https://code.claude.com/docs/en/hooks#reference-scripts-by-path)
- **Breaks for worktrees.** "If Claude enters a worktree ... Claude Code keeps `${CLAUDE_PROJECT_DIR}` where it was". Meanwhile "the `cwd` field in the hook's input JSON is the worktree root after Claude enters a worktree". [hooks#reference-scripts-by-path](https://code.claude.com/docs/en/hooks#reference-scripts-by-path), "Worktrees are different" note
  - The script path in `settings-hooks.json` is fine, since the main checkout's `.claude/hooks/` still exists.
  - `check-before-stop.sh`'s `cd "$CLAUDE_PROJECT_DIR"` checks the wrong tree.
  - `protect-tests.sh` is unaffected, because it derives the repo from `dirname "$path"`.
- **Holds, but not as a regex.** A matcher with "Only letters, digits, `_`, `-`, spaces, `,`, and `|`" is evaluated as an "Exact string, or list of exact strings separated by `|` or `,`". Only matchers containing other characters become a JavaScript regex, which is unanchored: "`Edit.*` matches both `Edit` and `NotebookEdit`". [hooks#matcher-patterns](https://code.claude.com/docs/en/hooks#matcher-patterns)
  - So `Edit|MultiEdit|Write` matches exactly Edit, MultiEdit (dead) or Write.
- **Other ways a test file gets written that the hook misses:**
  - **Bash and PowerShell.** Any shell command can write a file. The SKILL already says this. On Windows without Git Bash, Claude Code doesn't register the Bash tool at all, and shell commands go through PowerShell. [hooks#powershell](https://code.claude.com/docs/en/hooks#powershell); [tools-reference](https://code.claude.com/docs/en/tools-reference)
    - Bash file-change diffs (`tool_response.bashEditDiff`, v2.1.269+) reach PostToolUse only. That feature is beta, best-effort, and the doc says to use it for review, "not to enforce a policy". [hooks#bash](https://code.claude.com/docs/en/hooks#bash)
  - **NotebookEdit.** This is a separate tool name, and `Edit` in an exact-match matcher doesn't cover it. It only edits Jupyter notebook cells, so it doesn't matter for JS/TS/Python test files. [tools-reference#notebookedit-tool-behavior](https://code.claude.com/docs/en/tools-reference#notebookedit-tool-behavior)
    - Its input field for the path isn't documented on the hooks page. `notebook_path` is **unconfirmed**, and the script would see an empty `file_path` and exit 0.
    - By contrast, the permission rule `Edit(...)` does cover NotebookEdit. [tools-reference](https://code.claude.com/docs/en/tools-reference), permission table
  - **Code Mode (`REPL` tool).** Calls made from Code Mode code reach PreToolUse hooks "under the tool's usual name", so an Edit inside REPL code still hits the `Edit` hook. [code-mode](https://code.claude.com/docs/en/code-mode)
    - Since v2.1.329, a PreToolUse hook that errors no longer refuses a Code Mode call. Set `onFailure: "block"` on a hook that must refuse. [CHANGELOG 2.1.329](https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md)
  - **Subagents and workflows are covered.** "Hooks on tool events from settings files, managed policy settings, and plugins all apply inside subagents." [sub-agents#define-hooks-for-subagents](https://code.claude.com/docs/en/sub-agents#define-hooks-for-subagents)
  - **FileChanged** fires whatever wrote the file, but only after the change, and it has no decision control, so it can't block. [hooks#pretooluse](https://code.claude.com/docs/en/hooks#pretooluse)

## Q5. Better documented mechanisms

- **JSON `permissionDecision`** (command hook, exit 0, JSON on stdout). [hooks#pretooluse-decision-control](https://code.claude.com/docs/en/hooks#pretooluse-decision-control)
  - `"deny"` prevents the call, and `permissionDecisionReason` is shown to Claude.
  - "A hook that blocks by exiting 2 routes the same way as `"deny"`", so the current exit-2 approach works the same.
  - `"ask"` sends the call to the user's permission prompt with your reason, labelled `[settings]` or `[plugin:<name>]`. This is the main thing JSON gives over exit 2. "This edit removes an assertion in foo.test.ts, allow?" puts the override in front of the user in the moment and replaces the `.claude/allow-test-edits` file.
    - In auto mode, `"ask"` still goes to the permission prompt. [hooks#pretooluse-ask-decisions-in-auto-mode](https://code.claude.com/docs/en/hooks#pretooluse-ask-decisions-in-auto-mode)
    - In `-p` runs with no permission host, the call is denied, and Claude reads the reason. [hooks#pretooluse-decision-control](https://code.claude.com/docs/en/hooks#pretooluse-decision-control)
  - When hooks disagree, the precedence is `deny` > `defer` > `ask` > `allow`, and deny/ask permission rules are still evaluated. [hooks#pretooluse-decision-control](https://code.claude.com/docs/en/hooks#pretooluse-decision-control)
  - `additionalContext` can add guidance alongside the result. [hooks#pretooluse-decision-control](https://code.claude.com/docs/en/hooks#pretooluse-decision-control)
- **`updatedInput`** replaces the tool's whole input before it runs. [hooks#pretooluse-decision-control](https://code.claude.com/docs/en/hooks#pretooluse-decision-control)
  - It's not useful here. Silently rewriting Claude's test edit is worse than refusing it.
  - In auto mode, an `updatedInput` with no `permissionDecision` can be denied because the server reviewed the original input. Settings command hooks on Edit, Write and NotebookEdit are mostly exempt. [hooks#pretooluse-updatedinput-in-auto-mode](https://code.claude.com/docs/en/hooks#pretooluse-updatedinput-in-auto-mode)
- **Prompt hooks (`type: "prompt"`)** are supported on PreToolUse. [hooks#prompt-based-hooks](https://code.claude.com/docs/en/hooks#prompt-based-hooks)
  - They make a single-turn LLM call with the hook input via `$ARGUMENTS`, and the model returns `{"ok", "reason"}`. The model defaults to the "background functionality" model and can be overridden with `model`. The default timeout is 30 s.
  - On PreToolUse, `ok: false` denies the call and **by default ends the turn**. Set `continueOnBlock: true` to return the reason to Claude as a tool error so it can adjust, "equivalent to a command hook's `permissionDecision: "deny"`".
  - A model could judge an `old_string`/`new_string` pair semantically, for example noticing that `toEqual(3)` became `toBeGreaterThan(0)`, which line counting misses. The cost is one model call and up to 30 s per matched edit. Use an `if` filter such as `"Edit(**/*.test.*)"` to limit it to test files. [hooks#common-fields](https://code.claude.com/docs/en/hooks#common-fields)
  - It can't know whether the test exists on the base branch, because it only sees the input JSON.
  - A sensible layering: the command hook first (cheap and deterministic, handles the base-branch check), with a prompt hook only for edits the command hook lets through.
- **Agent hooks (`type: "agent"`)** spawn a subagent with Read, Grep and Glob for up to 50 turns, with a default timeout of 60 s. On `ok: false` they behave like a prompt hook with `continueOnBlock: true`. [hooks#agent-based-hooks](https://code.claude.com/docs/en/hooks#agent-based-hooks)
  - "Agent hooks are experimental ... For production workflows, prefer command hooks."
  - They could read the base version of the test file, but they're too slow and too unstable to run on every edit.
- **Permission deny rules** such as `Edit(**/*.test.ts)` block all edits to tests, which breaks the TDD loop. The `if` docs also say: "use the permission system rather than a hook to enforce a hard allow or deny". [hooks#how-if-patterns-match-bash-commands](https://code.claude.com/docs/en/hooks#how-if-patterns-match-bash-commands)
- **Conclusion.** None of these replaces the CI check, which remains the guarantee. The documented improvements worth adopting are `"ask"` for the override and, optionally, a prompt-hook second pass.

## Q6. Timeouts and SubagentStop

- **Default timeouts.** 600 s for `command`, `http` and `mcp_tool` hooks, 30 s for `prompt` and 60 s for `agent`. They can be set per handler with `timeout` in seconds. [hooks#common-fields](https://code.claude.com/docs/en/hooks#common-fields)
- **On timeout**, Claude Code cancels the hook and discards its output, "so on most events a timed-out hook renders no decision". [hooks#timeouts](https://code.claude.com/docs/en/hooks#timeouts)
  - For check-before-stop, that means Claude stops.
  - `onFailure` "has no effect" on Stop and SubagentStop hooks. [hooks#block-the-action-when-a-hook-fails](https://code.claude.com/docs/en/hooks#block-the-action-when-a-hook-fails)
  - Set an explicit `timeout` that fits typecheck, lint and related tests, and keep those checks fast.
- **Stop doesn't fire for subagents.** Stop "Runs when the main Claude Code agent has finished responding". It doesn't run after a user interrupt, and API errors fire StopFailure instead. [hooks#stop](https://code.claude.com/docs/en/hooks#stop)
  - Subagent completion fires **SubagentStop**, which matches on agent type and receives `stop_hook_active` too. [hooks#subagentstop](https://code.claude.com/docs/en/hooks#subagentstop)
  - A `Stop` hook in a subagent's *frontmatter* is converted to SubagentStop. [hooks#hooks-in-skills-and-agents](https://code.claude.com/docs/en/hooks#hooks-in-skills-and-agents); [sub-agents#hooks-in-subagent-frontmatter](https://code.claude.com/docs/en/sub-agents#hooks-in-subagent-frontmatter)
  - The settings-level `Stop` in `settings-hooks.json` therefore runs only when the main agent stops.
- **Caution if you add SubagentStop.** It also fires for Claude Code's internal agents, such as prompt suggestions and `/btw`. A hook with an omitted, `""` or `"*"` matcher runs for those too. [hooks#subagentstop-input](https://code.claude.com/docs/en/hooks#subagentstop-input)
  - Running the test suite there would fire on every internal agent finish, so leave it out unless you scope it with a matcher on specific agent types.
- **Multiple hooks.** Matching hooks for one event run in parallel. [hooks#hook-handler-fields](https://code.claude.com/docs/en/hooks#hook-handler-fields)

## Q7. Vitest and Jest flags

- **Vitest, holds.** `vitest related <files>` runs "only tests that cover a list of source files". It follows static imports, not dynamic `import(filepath)`. "All files should be relative to root folder." [vitest.dev/guide/cli#vitest-related](https://vitest.dev/guide/cli#vitest-related) (source: [`docs/guide/cli.md`](https://github.com/vitest-dev/vitest/blob/main/docs/guide/cli.md))
  - Vitest runs in watch mode by default, so pass `--run` "so that command can exit normally".
  - `related` "cannot be used with `--changed`". The doc suggests `vitest run --changed` as the git-based alternative.
  - The `git diff --name-only` paths are relative to the repo root, which matches only if the Vitest root is the repo root. In a monorepo where Vitest's root is a package directory, this is **unconfirmed**.
- **Vitest, holds.** `--run` means "Disable watch mode", and `--passWithNoTests` means "Pass when no tests are found". [vitest.dev/guide/cli](https://vitest.dev/guide/cli), options table (source: [`docs/guide/cli-generated.md`](https://github.com/vitest-dev/vitest/blob/main/docs/guide/cli-generated.md))
- **Vitest, unconfirmed.** Whether a changed *test* file passed to `related` runs itself, and how non-source paths such as `.md` are handled.
- **Jest, holds.** `--findRelatedTests <spaceSeparatedListOfSourceFiles>` will "Find and run the tests that cover a space separated list of source files". [jestjs.io/docs/cli#--findrelatedtests-spaceseparatedlistofsourcefiles](https://jestjs.io/docs/cli#--findrelatedtests-spaceseparatedlistofsourcefiles)
- **Jest, holds.** `--passWithNoTests` "Allows the test suite to pass when no files are found". [jestjs.io/docs/cli#--passwithnotests](https://jestjs.io/docs/cli#--passwithnotests)

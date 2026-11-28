# Tools that stop agents (or humans) from weakening tests: survey

Researched 2026-11-28. Subject: whether a maintained tool already does what `plugins/setup/skills/hooks/templates/hooks/protect-tests.sh` does. That script is a PreToolUse hook on Edit/Write. It blocks edits to test files that exist on the base branch when the edit adds a skip or focus marker, removes a test case, removes an assertion, or adds a loose matcher (`toBeTruthy`, `expect.anything`, ...). Its `--ci` mode runs the same check on the branch diff and also fails on deleted test files. It works by counting regex matches.

Sources: each tool's own repo, README, rule docs or docs site. Star counts, push dates and release dates come from the GitHub API on 2026-11-28. Blog posts were used only as leads. Anything not confirmed in a primary source is marked **(unconfirmed)**.

## Summary

**No maintained tool replaces our script.** Nothing found does all three of the things it does together:
- it scopes the check to tests that exist on the base branch, so tests that are new on this branch can still change freely during TDD;
- it counts test cases and assertions before and after the edit;
- it runs the same check in the session and in CI.

Some tools beat it on one axis each:

- **karanb192/claude-code-hooks `protect-tests`** (589 stars, MIT, updated 2026-11-26) is the most mature Claude Code hook in this space. It covers what ours misses on the shell side: `rm`/`git rm`/`mv` of tests, and skip markers written through `sed -i`, `perl -pi`, `>` and `tee`. Its skip-marker list is much broader, covering pytest, unittest, Jest/Vitest/Mocha, Go, JUnit/TestNG, NUnit/MSTest/xUnit, RSpec and Rust. It does **not** check removed assertions, removed test cases or loose matchers, and it doesn't exempt tests that are new on the branch.
- **hidevinliu/red-green-mode `rgm_anticheat.py`** (11 stars, MIT, v0.24.0 2026-10-05) is the closest match to our `--ci` mode, and richer. It is a stdlib-only Python scanner over the diff. It also catches tautological assertions, narrowed test selection (`testPathIgnorePatterns`, `--deselect`, `collect_ignore`) and CI downgrades (`continue-on-error: true`, `pytest || true`). It has a classifier for "provably weaker" assertions and an inline allow-with-reason escape hatch. It has one maintainer and few users.
- **ESLint rules plus runner flags** are the cheap, well-maintained layer for JS/TS skip and focus markers. The rules are `jest/` or `vitest/no-disabled-tests`, `no-focused-tests`, `no-commented-out-tests`, `expect-expect` and `no-restricted-matchers`. The runner flags are Vitest `allowOnly` (off in CI by default), Playwright `forbidOnly`, and Mocha `--forbid-only` (on in CI by default since v12) and `--forbid-pending`. These flag every occurrence in the repo, not just new ones, and they know nothing about assertions removed from existing tests.
- **Mutation and coverage gates don't catch a test-only weakening as usually set up.** cargo-mutants `--in-diff` and diff-cover only look at changed source lines, so an edit that touches only a test produces nothing to check. Stryker's incremental mode re-runs mutants whose killing test changed, so it *could* expose a weakened test, but it costs a full mutation baseline.

**Recommendation: combine, don't replace.**
1. Keep our hook and `--ci` mode. They are the only thing found that checks assertion and test-case counts with branch-new tests exempted.
2. Add the ESLint rules to CI as errors in JS/TS projects, and set `forbidOnly`/`allowOnly`/`--forbid-only` in the runner config. These are cheap, AST-based and maintained.
3. Borrow from karanb192 `protect-tests`: the Bash-side checks (our script's own header admits "Bash can still write the file") and its skip-marker list. Installing the plugin alongside ours also works. The two overlap only on skip markers.
4. Borrow from red-green-mode: the extra `--ci` categories (test-selection narrowing, CI strictness downgrades, `assert True`-style tautologies, new lint suppressions in test files) and the `# rgm-allow: <reason>` style escape hatch.
5. Optional: CODEOWNERS on test directories and runner config, plus a result-based test-count check (EnricoMi's action). This catches tests that vanish because the runner config changed, which no diff regex sees.

## Comparison table

| Tool | Detects | How | Languages / runners | Integration | Maintenance (2026-11-28) | Licence | Verdict |
|---|---|---|---|---|---|---|---|
| **Our `protect-tests.sh`** | added skip/focus, fewer test cases, fewer assertions, loose matchers; deleted tests (CI) | regex counts, scoped to tests on the base branch | JS/TS, Python, Go (configurable regexes) | Claude Code PreToolUse (Edit/Write), CLI `--ci` | ours | ours | keep |
| karanb192 `protect-tests` | delete/rename-away of tests, added skip/xfail/ignore markers (Edit, Write, shell edits); strict: new already-skipped files | Node script, regex plus shell-command parsing, counts markers | pytest, unittest, Jest/Mocha/Vitest, Go, JUnit/TestNG, NUnit/MSTest/xUnit, RSpec, Rust | Claude Code plugin (PreToolUse Bash/Edit/MultiEdit/Write), Codex plugin | repo 589 stars, plugin v1.3.6, last plugin commit 2026-11-26, no GitHub releases | MIT | **borrow** (or install alongside) |
| hidevinliu/red-green-mode | skips, lint/type suppressions, tautological assertions, deleted/rewritten assertions and tests, narrowed test selection, CI downgrades; optional mutation and point-patch checks | stdlib Python diff scanner, deterministic, no LLM | Python, JS/TS, Go, Rust, CI config | CLI, Claude Code Stop hook, CI | 11 stars, v0.24.0 2026-10-05 | MIT | **borrow** (trial in CI) |
| smixs/code-quality | deleted, skipped and weakened tests, mocks added, baseline touched; diff coverage, CRAP | deterministic script (lizard, ast-grep, lcov, ...) | 12 languages | git hooks, Claude/Codex Stop hook; **advisory only, never blocks** | 21 stars, v1.3.3 2026-09-28 | MIT | skip (borrow taxonomy) |
| hahahahahahahahah6/agent-guard | tests changed or deleted while no source changed (Stop); cheat patterns; Bash write-target extraction | file hashes at SessionStart vs Stop; regex; optional LLM reviewer | JS/TS, Python (mutation checker) | Claude Code, Codex, Gemini CLI hooks | 0 stars, v0.7.1 2026-11-06 | MIT | skip (borrow the "tests changed, source didn't" idea) |
| nizos/tdd-guard / nizos/probity | TDD violations (implementation before a failing test, over-implementation) | LLM judgement on each write; Probity also has pattern rules | Vitest, Jest, pytest, PHPUnit, Go, Rust, RSpec, ... | Claude Code plugin; Probity also Codex and Copilot CLI | tdd-guard 2,388 stars, v1.7.0 2026-06-23; probity 258 stars, v1.10.1 2026-09-15 | MIT | skip (different job) |
| eslint-plugin-jest | `.skip`/`x*`, `.only`/`f*`, commented-out tests, tests without `expect`, banned matchers | ESLint AST rules | Jest | ESLint (editor, pre-commit, CI) | 1,173 stars, v29.17.2 2026-11-26 | MIT | **adopt** in CI |
| @vitest/eslint-plugin | same rule set as eslint-plugin-jest | ESLint AST rules | Vitest | ESLint | 520 stars, v1.6.28 2026-10-22 | MIT | **adopt** in CI |
| eslint-plugin-playwright | `no-skipped-test`, `no-focused-test`, `expect-expect`, `no-restricted-matchers`, ... | ESLint AST rules | Playwright | ESLint | 399 stars, v2.12.2 2026-11-02 | MIT | adopt where Playwright is used |
| eslint-plugin-mocha | `no-pending-tests`, `no-exclusive-tests` | ESLint AST rules | Mocha | ESLint | 288 stars, v12.0.2 2026-08-04 | MIT | adopt where Mocha is used |
| Runner flags (Vitest `allowOnly`, Playwright `forbidOnly`, Mocha `--forbid-only`/`--forbid-pending`) | `.only` (all three); skipped tests (Mocha) | runtime | each runner | runner config | part of each runner | each runner's | **adopt** |
| pytest-error-for-skips | any skipped test fails the run | pytest plugin | pytest | CLI flag `--error-for-skips` | 3 stars, last push and release 2.0.2 2019-12-19 | MIT | skip (stale) |
| testomatio/check-tests | added, removed and skipped tests in a PR; fails on `.only`; can close PRs that add skips | AST parse of JS test files | JS runners (Jest, Mocha, Vitest, Playwright, Cypress, ...) | GitHub Action, CLI | 20 stars, 0.22.2 2026-10-14 | MIT (package.json) | skip (optional reporter) |
| EnricoMi/publish-unit-test-result-action | removed tests and newly skipped tests vs the default branch (PR comment) | compares test-result files (JUnit XML etc.) | anything that emits supported result files | GitHub Action | 757 stars, v2.26.0 2026-11-06 | Apache-2.0 | borrow (result-based count idea) |
| danger-plugin-no-test-shortcuts | `.only`/`.skip` in new or modified test files | Danger rule | JS | Danger | 4 stars, last push 2018-10-04 | MIT | skip (stale) |
| StrykerJS incremental | mutants that survive, re-run when the killing test changed | mutation testing | JS/TS | CLI | 3,438 stars, v10.1.1 2026-10-23 | Apache-2.0 | skip for now |
| cargo-mutants `--in-diff` | mutants in changed source regions | mutation testing | Rust | CLI | 1,418 stars, v27.1.0 2026-06-02 | MIT | skip (misses test-only changes) |
| PIT / Arcmutate git | mutants in changed lines (git integration is Arcmutate, commercial) | mutation testing | JVM | Maven/Gradle | pitest 1,897 stars, 1.30.2 2026-11-05 | Apache-2.0 (PIT); Arcmutate licensed | skip |
| mutmut | re-runs mutants when a covering test file changes | mutation testing | Python | CLI | 1,605 stars, 3.8.0 2026-09-12 | BSD-3-Clause | skip for now |
| diff-cover | coverage of changed lines below a threshold | coverage XML/LCov vs git diff | any language with Cobertura/JaCoCo/LCov output | CLI | 852 stars, v11.0.5 2026-11-27 | Apache-2.0 | skip (misses test-only changes) |
| Codecov project status | overall coverage drop vs base | coverage upload, SaaS | any | GitHub status check | SaaS | not checked | optional (catches deleted tests, not weakened ones) |

---

## 1. Claude Code hook projects and plugins

### karanb192/claude-code-hooks: `protect-tests` plugin

- **Detects:** Bash `rm`/`unlink`/`shred`/`trash`/`git rm` of test files or directories, `find -delete`, and `mv` of tests into `/tmp`, the trash or `/dev/null`. Renames of tests to disabled names (`.bak`, `.disabled`, ...) or to names the runner doesn't collect. Edits, Writes and shell in-place edits or redirects (`sed -i`, `perl -pi`, `awk -i inplace`, `>`, `>>`, `tee`) that add a skip/xfail/ignore marker to an existing test file. At the `strict` level, new test files that are already skipped. It does **not** block "editing test bodies: only removal and disabling". ([README](https://github.com/karanb192/claude-code-hooks/blob/main/plugins/protect-tests/README.md))
- **How:** a Node script. It counts markers rather than just detecting them, so a second `it.skip(` still counts. It judges an Edit on the file as it will be after the edit. It parses shell commands per `;`/`&&` segment and tracks `cd`. For simple literal `sed`/`grep` pipelines it computes the resulting content. It fails closed from 1.3.0. ([README](https://github.com/karanb192/claude-code-hooks/blob/main/plugins/protect-tests/README.md))
- **Languages:** markers for pytest (including `pytestmark`), unittest (`skip*`, `expectedFailure`, `self.skipTest`), jest/mocha/vitest (`.skip`, `.skipIf`, `.todo`, `xit`, `this.skip()`), Go `t.Skip*`, JUnit `@Disabled*`/`@Ignore`, TestNG `enabled = false`, NUnit/MSTest `[Ignore]`, xUnit `Skip =`, RSpec `xit`/`skip`/`pending`, and Rust `#[ignore]`. Test files are recognised by folder, by name, and, for markers, by test definitions in the file's own text (catches Rust inline tests in `src/`). ([README](https://github.com/karanb192/claude-code-hooks/blob/main/plugins/protect-tests/README.md))
- **Integration:** a Claude Code plugin from the repo's marketplace (`/plugin install protect-tests@claude-code-hooks`) and a Codex CLI plugin. One PreToolUse hook on `Bash|Edit|MultiEdit|Write`. Levels are set with `HOOK_SAFETY_LEVEL`. ([README](https://github.com/karanb192/claude-code-hooks/blob/main/plugins/protect-tests/README.md))
- **Maintenance:** repo has 589 stars; last commit touching `plugins/protect-tests` on 2026-11-26; plugin version 1.3.6 ([plugin.json](https://github.com/karanb192/claude-code-hooks/blob/main/plugins/protect-tests/.claude-plugin/plugin.json)). No GitHub releases.
- **Licence:** MIT ([plugin.json](https://github.com/karanb192/claude-code-hooks/blob/main/plugins/protect-tests/.claude-plugin/plugin.json)).
- **Versus ours:** it covers the shell bypass and many more markers. It has no assertion or test-case counts and no loose-matcher check. It has no base-branch scoping: "existing test file" means the file on disk, so a test that is new on the branch gets the same protection against added skips. It has no CI mode.
- **Verdict: borrow.** Port the marker list and the Bash-side checks for delete, rename and in-place edit, or install the plugin next to ours. The overlap is only skip markers, and two denials for the same reason do no harm.

### hidevinliu/red-green-mode

- **Detects:** the anti-cheat scanner has "10 categories — 8 blocking, 2 advisory": test skips in Python/JS-TS/Go-Rust; lint and type suppressions (`# type: ignore`, `eslint-disable`, `#[allow(...)]`); trivially true or neutralised assertions (`assert x or True`, `if False:`, `except AssertionError`); deleted or rewritten assertions and tests; narrowed test selection (`--deselect`, `-k "not …"`, `collect_ignore`, `testPathIgnorePatterns`); CI strictness downgrades (`continue-on-error: true`, `pytest || true`); and two warn-only smells (mocking the thing under test, "hardcoded to pass" comments). "Assertions that were only moved are not findings." ([README](https://github.com/hidevinliu/red-green-mode/blob/main/README.md))
- **How:** "Zero dependencies, pure Python stdlib, no network, no LLM calls". It reads only the added and removed lines of a diff. A CI profile downgrades rewritten assertions and suppressions to warnings, but still blocks skips, "net loss of assertions or tests", narrowed selection, and rewrites that are provably weaker (`== 42` → `is not None`). Optional gates cover mutation (`rgm_mutation.py`) and point-patch detection (`rgm_pointpatch.py`). Escape hatch: an inline `# rgm-allow: <reason>`. ([README](https://github.com/hidevinliu/red-green-mode/blob/main/README.md))
- **Self-reported benchmark** (not independently verified): 55/55 seeded cheats blocked, and 3.7% of 630 real merged PRs blocked with no false detections on hand audit ([README](https://github.com/hidevinliu/red-green-mode/blob/main/README.md), [bench/](https://github.com/hidevinliu/red-green-mode/tree/main/bench)).
- **Integration:** CLI (`rgm_anticheat.py scan --diff-file`), an optional Claude Code Stop hook (`tools/rgm_stop_hook.sh`, exits 2 when the gate fails), and CI ([README](https://github.com/hidevinliu/red-green-mode/blob/main/README.md)).
- **Maintenance:** 11 stars; v0.24.0 on 2026-10-05; last push 2026-10-05. **Licence:** MIT.
- **Versus ours:** it is a richer version of our `--ci` mode. It has no PreToolUse (per-edit) hook, and no base-branch exemption is documented **(unconfirmed)**.
- **Verdict: borrow,** and maybe trial it in CI next to `--ci`. Copy the categories we lack (selection narrowing, CI downgrades, tautologies, new suppressions in test files) and the allow-with-reason pattern. Small user base and a single maintainer, so don't depend on it.

### smixs/code-quality

- **Detects:** deleted tests (`tamper/test-deleted`), skipped tests, weakened assertions (dropped asserts, `toEqual` → `toBeTruthy`), mocks added, baseline files touched; also diff coverage, CRAP and complexity ([README](https://github.com/smixs/code-quality/blob/main/README.md)).
- **How:** deterministic: "No model is asked for an opinion". Built on lizard, ast-grep, lcov and others. An optional "Jev" classifier judges test hunks. ([README](https://github.com/smixs/code-quality/blob/main/README.md))
- **Integration:** git hooks plus Stop/UserPromptSubmit/PreToolUse hooks for Claude Code, Codex, pi and OpenCode. **"Nothing here stops the agent. No hook refuses a commit, a push, a shell command or the end of a turn."** `check` exits 1 on findings, so CI can gate on it. ([README](https://github.com/smixs/code-quality/blob/main/README.md))
- **Maintenance:** 21 stars; v1.3.3 on 2026-09-28. **Licence:** MIT. Needs Bun.
- **Verdict: skip.** Advisory by design is the opposite of what our hook is for. Its tamper taxonomy (cited as coming from TRACE, arXiv 2601.20103) is a useful checklist.

### hahahahahahahahah6/agent-guard

- **Detects:** a test-tampering guard snapshots hashes of every test and source file on SessionStart and diffs them on Stop. "If test files were modified or deleted while no source file changed, the stop is blocked until the agent proves each changed test actually fails without the fix". There is also a cheat-sniffing PreToolUse guard (RNG rigging, mocking the unit under test, `conftest.py` plants), a "cross-tool write guard" that pulls write targets out of Bash (`>`, heredocs, `sed -i`, `tee`, `cp`/`mv`), a regex-based mutation checker, and an optional LLM "semantic reviewer". ([README](https://github.com/hahahahahahahahah6/agent-guard/blob/main/README.md))
- **Integration:** Claude Code, Codex CLI and Gemini CLI hooks; Python stdlib only. **Maintenance:** 0 stars; v0.7.1 on 2026-11-06. **Licence:** MIT.
- **Verdict: skip.** It has no users. The heuristic "test changed and no source changed" is cheap and worth remembering for a Stop hook.

### nizos/tdd-guard and nizos/probity

- **What:** TDD enforcement. It "Blocks implementation without failing tests" and "Prevents code beyond current test requirements", using a validation model ([tdd-guard README](https://github.com/nizos/tdd-guard/blob/main/README.md)). The README says TDD Guard "grew into Probity", which new projects should use. Probity's rules can be "deterministic, matching commands or file content by string or regex, or AI-validated". It has built-ins `enforceTdd()`, `forbidCommandPattern()`, `requireCommand()` and `forbidContentPattern()`. ([probity README](https://github.com/nizos/probity/blob/main/README.md))
- **Supports:** tdd-guard works with Vitest, Jest, Storybook, pytest, PHPUnit, Go, Rust, RSpec and Minitest through reporters. Probity reads the agent transcript, so it works with any runner, on Claude Code, Codex and Copilot CLI.
- **Maintenance:** tdd-guard has 2,388 stars, v1.7.0 on 2026-06-23 and a last push on 2026-11-03. Probity has 258 stars and v1.10.1 on 2026-09-15. **Licence:** MIT (both).
- **Versus ours:** it does a different job. Neither README lists "block weakening an existing test" as a built-in rule. `forbidContentPattern()` could express a skip-marker ban, but not before/after counts. tdd-guard's own [enforcement doc](https://github.com/nizos/tdd-guard/blob/main/docs/enforcement.md) admits the same Bash bypass ours has, and suggests denying `Bash(sed:*)`, `Bash(awk:*)` and similar.
- **Verdict: skip** for test protection.

### Others seen, too small to assess

- **krites-dev/krites** (2 stars, Apache-2.0, pushed 2026-11-22): a Stop gate that runs the repo's checks and blocks on failure. Its GitHub description mentions "protected tests". The README says it installs from `anthropic-plugin-directory` ([README](https://github.com/krites-dev/krites/blob/main/README.md)). How the test protection works is **unconfirmed**.
- **JeelGajera/OpenInvar** (5 stars, Apache-2.0, v0.3.0 2026-09-15): `openinvar audit` reports "a test that stopped covering a symbol the same diff changed", using a symbol graph, deterministic ([README](https://github.com/JeelGajera/OpenInvar/blob/master/README.md)).
- **OCLily/claude-code-gates** (0 stars, MIT): an excerpt of a private setup, "meant to be read and adapted, not installed", with comments in German ([README](https://github.com/OCLily/claude-code-gates/blob/main/README.md)).
- **anthropics/claude-code**: `examples/hooks/` holds only `bash_command_validator_example.py` ([repo](https://github.com/anthropics/claude-code/tree/main/examples/hooks)). There is no first-party test-protection hook.
- **Built-in Claude Code controls** are complementary, not a replacement. `Edit` deny rules "apply to all built-in tools that edit files" and, for Bash commands Claude Code can analyse, also to redirection targets and to `sed`/`tee`. They "don't apply to arbitrary subprocesses", so the docs point to the sandbox for OS-level enforcement ([permissions docs](https://code.claude.com/docs/en/permissions)). A deny rule on test paths would block *all* test edits, including TDD on new tests, which is why a content-aware hook is still needed.

## 2. CI checks, GitHub Actions and linters for skipped, focused or removed tests

### eslint-plugin-jest

- **Rules:** [`no-disabled-tests`](https://github.com/jest-community/eslint-plugin-jest/blob/main/docs/rules/no-disabled-tests.md) ("Disallow disabled tests"; warns in `recommended`). [`no-focused-tests`](https://github.com/jest-community/eslint-plugin-jest/blob/main/docs/rules/no-focused-tests.md) (error in `recommended`). [`no-commented-out-tests`](https://github.com/jest-community/eslint-plugin-jest/blob/main/docs/rules/no-commented-out-tests.md). [`expect-expect`](https://github.com/jest-community/eslint-plugin-jest/blob/main/docs/rules/expect-expect.md) ("Ensure that there is at least one `expect` call made in a test"). [`no-restricted-matchers`](https://github.com/jest-community/eslint-plugin-jest/blob/main/docs/rules/no-restricted-matchers.md) bans chosen matchers and modifiers. It is empty by default, and each permutation (`not.`, `resolves.`, ...) must be listed separately.
- **How:** ESLint AST. **Maintenance:** 1,173 stars; v29.17.2 on 2026-11-26. **Licence:** MIT.
- **Versus ours:** AST-accurate, but it judges the whole file state, not the change. It flags every skip, including old ones, and it can't see that an assertion was *removed*. `no-restricted-matchers` with `toBeTruthy`/`toBeDefined`/`toBeFalsy` set to error is a stronger version of our `LOOSE` regex, but it also bans legitimate new uses.
- **Verdict: adopt** in CI as `error` for JS/TS projects. Note that an agent can add `// eslint-disable-next-line`, which red-green-mode flags and our script doesn't.

### @vitest/eslint-plugin

- **Rules:** the same set, including `no-disabled-tests`, `no-focused-tests`, `no-commented-out-tests`, `expect-expect`, `no-restricted-matchers`, `prefer-strict-boolean-matchers` and `warn-todo` ([rules dir](https://github.com/vitest-dev/eslint-plugin-vitest/tree/main/docs/rules); [no-disabled-tests](https://github.com/vitest-dev/eslint-plugin-vitest/blob/main/docs/rules/no-disabled-tests.md) warns in `recommended`). Package `@vitest/eslint-plugin` ([README](https://github.com/vitest-dev/eslint-plugin-vitest/blob/main/README.md)).
- **Maintenance:** 520 stars; v1.6.28 on 2026-10-22. **Licence:** MIT. **Verdict: adopt** for Vitest projects.

### eslint-plugin-playwright and eslint-plugin-mocha

- Playwright: `no-skipped-test`, `no-focused-test`, `expect-expect`, `no-commented-out-tests`, `no-restricted-matchers` ([docs/rules](https://github.com/mskelton/eslint-plugin-playwright/tree/main/docs/rules)). 399 stars; v2.12.2 on 2026-11-02; MIT.
- Mocha: `no-pending-tests`, `no-exclusive-tests` ([documentation/rules](https://github.com/lo1tuma/eslint-plugin-mocha/tree/main/documentation/rules)). 288 stars; v12.0.2 on 2026-08-04; MIT.
- **Verdict: adopt** where those runners are used.

### Runner-native flags

- **Vitest `allowOnly`:** default `!process.env.CI`. "By default, Vitest does not permit tests marked with the only flag in Continuous Integration (CI) environments." ([docs](https://vitest.dev/config/allowonly))
- **Playwright `forbidOnly`:** "Whether to exit with an error if any tests or groups are marked as test.only() or test.describe.only(). Useful on CI." The example is `forbidOnly: !!process.env.CI`. ([docs](https://playwright.dev/docs/api/class-testconfig#test-config-forbid-only))
- **Mocha `--forbid-only`:** "Since v12, it defaults to `true` when the `CI` environment variable is set". `--forbid-pending` fails on any skipped test. ([CLI docs](https://mochajs.org/running/cli/))
- **Jest:** no equivalent built-in flag was found in this pass **(unconfirmed)**. Use the ESLint rule.
- **Verdict: adopt.** These are free, and a focus marker is the one change that silently shrinks the suite. Our script already counts `.only` as a skip marker.

### pytest-error-for-skips

- `--error-for-skips` turns every skipped test into a failure ([PyPI](https://pypi.org/project/pytest-error-for-skips/), [repo](https://github.com/jankatins/pytest-error-for-skips)). Version 2.0.2 is the latest, uploaded 2019-12-19; last push 2019-12-19; 3 stars; MIT.
- **Verdict: skip** (stale, and all-or-nothing). No maintained pytest plugin for "fail on newly skipped tests" was found.

### testomatio/check-tests

- **Detects:** "Uses AST parser to analyze tests", "Detects added, removed, skipped tests", "Fails when finds `.only` exclusive tests". Options: `close-on-skipped` (closes PRs that introduce skipped tests) and CLI `--no-skipped` ([README](https://github.com/testomatio/check-tests/blob/master/README.md)). Frameworks: codeceptjs, Cypress, Jasmine, Jest, Mocha, Playwright, Vitest and others; JavaScript/TypeScript only.
- **Integration:** GitHub Action and CLI. **Maintenance:** 20 stars; 0.22.2 on 2026-10-14. **Licence:** MIT according to `package.json` ([package.json](https://github.com/testomatio/check-tests/blob/master/package.json)). GitHub detects no LICENSE file.
- **Versus ours:** it counts tests per PR through an AST, so it is more accurate than our `TEST_CASES` regex for JS. No option to fail on *removed* tests is documented **(unconfirmed)**. It is built around the testomat.io product.
- **Verdict: skip.** At most, use it as a PR reporter.

### EnricoMi/publish-unit-test-result-action

- **Detects:** "Pull request comments highlight removal of tests or tests that the pull request moves into skip state". This needs `check_run_annotations` to contain `all tests` and `skipped tests`. "For simplicity, 'disabled' tests count towards 'skipped' tests." `fail_on` covers only failures and errors, so removals are reported but don't fail the check. ([README](https://github.com/EnricoMi/publish-unit-test-result-action/blob/master/README.md))
- **How:** it compares test-result files against the default branch, so it works for any runner that emits supported result files.
- **Maintenance:** 757 stars; v2.26.0 on 2026-11-06. **Licence:** Apache-2.0.
- **Versus ours:** it works on results, not source. That means it sees tests that vanish because of a runner-config change (an `exclude` glob, `testPathIgnorePatterns`), which our script and every diff regex miss.
- **Verdict: borrow the idea.** A result-based test-count check against the base branch closes the config-exclusion gap. Adopt the action itself only if PR-comment visibility is enough.

### Danger

- `danger-plugin-no-test-shortcuts` fails the build on `.only` in new or modified test files ([danger.systems plugin page](https://danger.systems/js/plugins/danger-plugin-no-test-shortcuts)). Repo [macklinu/danger-plugin-no-test-shortcuts](https://github.com/macklinu/danger-plugin-no-test-shortcuts): 4 stars, last push 2018-10-04, MIT. Danger itself is active ([danger/danger-js](https://github.com/danger/danger-js): 5,520 stars, 14.1.0 on 2026-10-26, MIT).
- **Verdict: skip.** The plugin is stale. A custom Dangerfile could replace `--ci`, but it adds a dependency for no gain.

### "Test deletion" checks

No maintained, packaged GitHub Action whose job is "fail when a PR deletes or weakens existing tests" was found. The search turned up only per-repo workflows in pull requests (e.g. [armoriq/.github#199](https://github.com/armoriq/.github/pull/199), [scuttletoby/t3code#363](https://github.com/scuttletoby/t3code/pull/363)), not released tools. Our `--ci` mode, red-green-mode and smixs/code-quality (`check` exits 1) are the options.

## 3. Detecting weakened assertions: mutation, counts, coverage

**The key finding for this category:** most diff-scoped tools key on changed *source* lines. A PR that only weakens a test has no changed source lines, so it gives these tools nothing to check.

### StrykerJS incremental mode

- `--incremental` (since 6.2) stores results in `reports/stryker-incremental.json`. "A killed mutant is reused if its culprit test still exists and is unchanged". For Jest, Vitest and Cucumber, "Stryker will do a detailed diff to see which specific tests changed". It has **no** `--since`/git-ref option: changes are detected against the stored report only. `--force --mutate src/app.js:5-7` reruns line ranges. ([docs](https://stryker-mutator.io/docs/stryker-js/incremental/))
- **Implication:** if the incremental report from `main` is cached, a PR that weakens a test makes the mutants that test used to kill re-run, and they show up as survivors. This is the one mutation setup found that targets our exact case. It needs a full baseline run and a cache, which is expensive.
- 3,438 stars; v10.1.1 on 2026-10-23; Apache-2.0. **Verdict: skip for now.** Revisit if a project already runs Stryker.

### cargo-mutants `--in-diff`

- "tests only mutants that overlap with regions changed in the diff". The docs recommend running it on the PR diff, and note it is not a substitute for a full run. Only Rust source is matched, so a diff that touches only tests produces no mutants. ([docs](https://mutants.rs/in-diff.html))
- 1,418 stars; v27.1.0 on 2026-06-02; MIT. **Verdict: skip** for this purpose.

### PIT and Arcmutate

- Core PIT has history files for incremental analysis (`historyInputFile`, `historyOutputFile`, `withHistory`) ([Maven quickstart](https://pitest.org/quickstart/maven/)). The old `scmMutationCoverage` goal was removed in commit "remove scm mojo" on 2025-02-03 ([commit](https://github.com/hcoles/pitest/commit/a099fe83df5def994f94d8838f28d789c4a4749c)).
- Git and PR scoping (`-Dfeatures=+GIT(from[HEAD~1])`) is Arcmutate. It needs a licence, which is "free for OSS projects of any size" ([pitest blog: PR setup](https://blog.pitest.org/pitest-pr-setup/)).
- pitest: 1,897 stars; 1.30.2 on 2026-11-05; Apache-2.0. **Verdict: skip** (JVM only; the git feature is commercial).

### mutmut

- Incremental: "mutmut only re-tests mutants in functions whose source changed". "If you edit or delete a test file, mutmut re-runs the mutants of the functions its tests covered, so removing an assertion won't leave old `killed` results around." It has no git-ref diff mode. ([README](https://github.com/boxed/mutmut/blob/main/README.rst))
- 1,605 stars; 3.8.0 on 2026-09-12; BSD-3-Clause. **Verdict: skip for now.** Like Stryker, it would catch a weakened test given a cached baseline.

### Assertion-count and test-count regression checks

- The only tools found that compare assertion counts before and after a change are red-green-mode ("net loss of assertions or tests" blocks in CI) and smixs/code-quality (`tamper/assertion-weakened`), both covered above. There are small runtime assertion counters (e.g. `chai-assertions-count`), but they count per test run, not per diff. No credible maintained standalone tool exists.
- Test-count regression from results: EnricoMi's action (section 2) reports it.
- Runtime "a test must assert": Jest/Vitest `expect.hasAssertions()` and the `prefer-expect-assertions` rule exist ([vitest rules dir](https://github.com/vitest-dev/eslint-plugin-vitest/tree/main/docs/rules)). They guard against empty tests, not against fewer assertions.

### Coverage-drop gates

- **diff-cover** "compares an XML coverage report" (Cobertura, JaCoCo, LCov) with the git diff against `origin/main` (`--compare-branch`), and fails with `--fail-under=80` ([README](https://github.com/Bachmann1234/diff_cover/blob/main/README.rst)). 852 stars; v11.0.5 on 2026-11-27; Apache-2.0. It only measures changed source lines, so it misses deleted and weakened tests. **Verdict: skip** for this purpose. It is useful for its own reasons.
- **Codecov:** the `codecov/project` status with `target: auto` compares against the base commit, and `threshold` sets the allowed drop. `codecov/patch` "only measures lines adjusted in the pull request" ([docs](https://docs.codecov.com/docs/commit-status)). Project status catches *deleted* tests that uncovered code. It doesn't catch *weakened* assertions, because coverage stays the same when an `expect` is dropped. **Verdict: optional.**

## 4. The two reference articles

### developertoolkit.ai "Protect the oracle"

Leads from [the page](https://developertoolkit.ai/en/workflows/test/protect-the-oracle/), checked against primary sources:
- CODEOWNERS on test directories, runner configs and `.github/` with "Require review from Code Owners". This is a GitHub feature, not a tool. Recommended in addition to our hook.
- A "base-oracle check": run the base branch's tests against the PR code in a required workflow stored outside the PR's reach. This is a technique, not a packaged tool. It is the strongest guarantee found, because a weakened test is simply never run.
- A "weakening audit" diff analyser for `.skip`, dropped assertions, snapshot churn and config edits. The page names no tool; it describes what our `--ci` does.
- Claude Code `permissions.deny` and `sandbox.filesystem.denyWrite`, confirmed in the [permissions docs](https://code.claude.com/docs/en/permissions) (see section 1).
- `npx @wondelai/harness-audit`: [wondelai/harness-audit](https://github.com/wondelai/harness-audit) (1 star, MIT, v0.2.0 on 2026-11-28) scores a repo's agent harness on a 0–5 ladder ([README](https://github.com/wondelai/harness-audit/blob/main/README.md)). It audits a repo's setup and doesn't detect weakened tests itself. **Skip.**

### vincentschmalbach.com

[The article](https://www.vincentschmalbach.com/how-to-stop-a-coding-agent-from-weakening-or-faking-tests-to-make-them-pass/) names no hooks, actions or lint rules. It recommends techniques: a trusted runner outside the agent's control, a fresh checkout with the trusted tests reapplied, reviewing test and config edits, held-out tests, and mutation testing. It points to Microsoft's mutation-testing guidance and NIST's evaluation-cheating practices. No tool to adopt.

## Gaps in our script these sources expose

Each item names the source that handles it.
1. **Shell writes:** `sed -i`, `>`, `tee`, `rm` and `mv` bypass an Edit/Write hook (karanb192 `protect-tests`; agent-guard's cross-tool write guard; Claude Code `Edit` deny rules partly cover redirects and `sed`/`tee`).
2. **Runner-config exclusion:** `exclude`, `testPathIgnorePatterns`, `collect_ignore`, `--deselect` (red-green-mode; result-based counts from EnricoMi's action).
3. **CI downgrades:** `continue-on-error: true`, `|| true` (red-green-mode).
4. **Tautologies and suppressions:** `assert True`, `expect(true).toBe(true)`, new `eslint-disable` lines in tests (red-green-mode).
5. **Marker coverage:** `pytestmark`, `self.skipTest`, `unittest.expectedFailure`, Rust `#[ignore]`, TestNG/xUnit/NUnit/RSpec forms (karanb192 `protect-tests`).
6. **Stale `MultiEdit` branch:** the sibling note [claude-code-hooks-test-protection.md](claude-code-hooks-test-protection.md) found that MultiEdit no longer exists in Claude Code.

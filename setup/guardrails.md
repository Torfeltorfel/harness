# Guardrails

Everything worth considering for a project's CI and guardrails. Run it with `/engineering:wayfinder https://github.com/Torfeltorfel/harness/blob/main/setup/guardrails.md`.

**Be the skeptic.** Each entry costs setup, maintenance and speed, so only what pays off at the project's *current* stage goes in.

1. **Read the project:** its stage (spike, early build, live with users), who works on it, what it already has (CI, hooks, lint, tests, deploys), and where it actually breaks today.
2. **Judge every entry** here and in [`lintRules.md`](lintRules.md): **now**, **later** (name the trigger, e.g. "once there is a second contributor"), or **skip** (say why). A new project usually needs only a few things now. Never adopt the whole list.
3. **Small set:** if the **now** list is two or three items with no open questions, present the verdicts as one short table and set them up directly; no map needed.
4. **Otherwise chart a map.** Destination: every **now** pick runs green on the current code. Notes: carry execution into the map (set up each pick, using its current docs, not memory), and keep the now / later / skip verdicts with their triggers.

Done when every pick runs green. Report what was added and the **later** list with its triggers.

## CI practices

- **Run on PRs and on pushes to `main`** (and `develop` if you use it).
- **Cancel stale runs:** a `concurrency` group per PR with `cancel-in-progress`, so only the latest commit gets checked.
- **One job per check:** lint, typecheck and test run in parallel and fail separately, so the failing check is obvious.
- **Reproducible installs:** a frozen lockfile (`yarn install --immutable`, `npm ci`), a pinned Node version and a dependency cache.
- **Annotate the diff:** problem matchers and test reporters (e.g. Vitest's `github-actions` reporter) put errors on the changed lines.
- **Smoke-test a real deploy:** deploy a preview and hit the key endpoints. Fail on 5xx responses.
- **Scope PR scans to the diff:** health checks such as React Doctor report only the new issues on PRs and track the trend on `main`.
- **Least-privilege permissions:** give each workflow and job only the `permissions` it needs.
- **Auto-merge safe dependency bumps:** merge Dependabot's minor and patch updates once every check passes. Majors and GitHub Actions bumps stay manual.
- **Protect existing tests:** stop agents getting to green by weakening a test that exists on the base branch (fewer test cases or assertions, looser matchers, skip markers, deleted tests). Optional Claude Code hooks for Edit/Write and Bash, plus the same check in CI on the PR diff, which is the part an agent can't route around. Pays off once agents change code without a human reading every test diff. Setup and limits: [`protect-tests/`](protect-tests/README.md).
- **Mirror CI locally:** a pre-commit hook runs the same lint and typecheck on staged files, so CI rarely catches surprises.

## Tools

Grouped by what they guard. Claude Code hooks and the built-in Bash sandbox aren't listed here: `/setup:hooks` installs them as safety defaults in every project. Optional hooks sit with the practice they back, e.g. **Protect existing tests**.

### Linting and code quality

Which rules to turn on is in [`lintRules.md`](lintRules.md).

- [anti-slop](https://github.com/dmmulroy/anti-slop): Oxlint rules that reject sloppy TS/JS patterns (e.g. double `as` casts, module mocking). You copy the rules into your repo instead of installing a package.
- [knip](https://knip.dev): finds unused files, exports and dependencies.
- [React Doctor](https://www.react.doctor): React health scan with a 0–100 score: complexity of components and hooks, duplicate JSX, correctness, accessibility and bundle size; optional unused-code and circular-import rules. Runs as a CLI or an oxlint plugin; `--scope changed` limits PR scans to new findings. React projects only. Pin the version and turn off telemetry (`--no-telemetry`, or `REACT_DOCTOR_NO_TELEMETRY=1` in CI). Don't install its agent skill: it fetches and follows a playbook that can change at the source without a version bump.

### Architecture

- [dependency-cruiser](https://github.com/sverweij/dependency-cruiser): enforces import boundaries between layers (e.g. ui must not import db). `/setup:ts-deep-modules` sets it up for deep-module packages.
- [Archify](https://github.com/tt-a1i/archify): agent skill that turns a codebase or plan into an interactive HTML diagram.

### Testing

- [Stryker](https://stryker-mutator.io/docs/): mutation testing that checks whether tests catch small code changes. JS/TS: `npm init stryker@latest`, then `npx stryker run`.

### Git hooks

- [lefthook](https://github.com/evilmartians/lefthook): runs lint and typecheck on staged files before every commit.

### Code intelligence

- [TypeScript LSP](https://code.claude.com/docs/en/plugins/code-intelligence): gives Claude Code go-to-definition, find-references and type errors right after each edit, instead of grep and a full `tsc` run. Two parts: install the server per machine (`npm install -g typescript-language-server typescript`, and check it with `which typescript-language-server`), then enable `typescript-lsp@claude-plugins-official` in the project's `.claude/settings.json`. The plugin only says how to start the server; it doesn't ship one. It doesn't replace the typecheck in `check-before-stop` or CI. TS/JS projects only.

### Agent sandboxing

- [Sandcastle](https://github.com/mattpocock/sandcastle): runs coding agents in a sandbox (macOS Seatbelt, Docker or cloud VMs) and merges their commits back from a branch.

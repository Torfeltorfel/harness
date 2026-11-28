---
name: sandbox
description: "Set up Sandcastle in this project so unattended agents work ready-for-agent issues in a native sandbox and open one PR per issue: upstream sandcastle init plus the harness layer."
disable-model-invocation: true
---

# Sandbox

Makes the sandbox factory plug-and-play in a project: after this, `npx tsx .sandcastle/main.ts` takes the next `ready-for-agent` issue to an open PR. Run it only when [`setup/guardrails.md`](https://github.com/Torfeltorfel/harness/blob/main/setup/guardrails.md) judges Sandcastle **now** (agents run unattended or several in parallel).

It runs upstream `sandcastle init`, then replaces its entry file and prompt with the harness layer next to this file:
- [`templates/main.ts`](templates/main.ts): picks issues on the host (skipping ones with an open agent PR or an open "blocked by" dependency), runs each in `seatbelt()` (macOS) or `bwrap()` (Linux/WSL2) on its own branch `agent/<issue#>`, then pushes the branch and opens a PR with `Closes #n`. It never merges, never touches the default branch, never closes issues. `--dry-run` shows what would run; `--watch` streams the agent's steps to stdout instead of `.sandcastle/logs/`.
- [`templates/agent.yml`](templates/agent.yml): optional GitHub Actions workflow. Labelling an issue runs `main` for it in `bwrap()` on an Ubuntu runner.
- [`templates/prompt.md`](templates/prompt.md): the agent follows `/engineering:implement`'s steps (that skill is user-only, so the prompt calls `engineering:tdd` and `engineering:code-review` directly), decides instead of asking, runs the checks, commits, and ends with a COMPLETE or BLOCKED signal.

The project owns what this writes (see Harness vs project in the harness README). Check flags and APIs against the [Sandcastle docs](https://github.com/mattpocock/sandcastle/tree/main/docs/guide) when you run this, not memory.

## Before you start

Stop and say what's missing if any of these fail:
- `/setup:engineering` has run: `docs/agents/issue-tracker.md` names **GitHub** (the only tracker supported here) and `docs/agents/triage-labels.md` maps the AFK role (`ready-for-agent`).
- A Node project with a lockfile, a clean tree on the default branch, `gh` logged in on the host.
- macOS 14+, or Linux/WSL2 with `bwrap` on `PATH`. `claude` on `PATH`.

## Steps

1. **Install, pinned.** Add `@ai-hero/sandcastle` as a devDependency at the exact current version (`npm view @ai-hero/sandcastle version`), with the project's package manager.
2. **Init, non-interactively.** `npx @ai-hero/sandcastle init --agent claude-code --sandbox <seatbelt|bwrap> --issue-tracker github-issues --template blank --create-label false --build-image false --install-template-deps false`. `blank`, because the harness files replace the template's loop (which merges into HEAD and closes issues). Init refuses if `.sandcastle/` exists: then compare the existing files with the templates and ask before overwriting.
3. **Overlay the harness layer.** Copy `templates/main.ts` over init's entry file, keeping init's file name (`main.ts` for `"type": "module"`, else `main.mts`), and `templates/prompt.md` over `.sandcastle/prompt.md`. Then adapt:
   - `main`: `AFK_LABEL` from `triage-labels.md`; `INSTALL` as the frozen-lockfile install (`yarn install --immutable`, `pnpm install --frozen-lockfile`, `npm ci`); `PLUGINS` as the harness plugins enabled for this project, in `.claude/settings.json` or the user's `~/.claude/settings.json`.
   - `prompt.md`: the checks line, with the project's real lint, typecheck and test commands (the same ones `check-before-stop` uses). Make the test command run once, not watch (e.g. `vitest --run`).
4. **Secrets.** `.sandcastle/.env.example` lists `CLAUDE_CODE_OAUTH_TOKEN` (from `claude setup-token`; parallel agents use up plan limits fast, `ANTHROPIC_API_KEY` is the per-token alternative) and `GH_TOKEN`. The prompt only reads the issue, so rewrite init's `GH_TOKEN` comment (it asks for read-write) to a fine-grained token for this repo with read-only Issues and Metadata; the host's own `gh` does the push and PR. Tell the user to comment out `GH_HOST` unless they use GitHub Enterprise. Make sure `.sandcastle/.gitignore` covers `.env`, `logs/` and `worktrees` (no trailing slash: step 5 turns it into a symlink, which `worktrees/` doesn't match).
5. **Keep tools out of the worktrees.** `main` links `.sandcastle/worktrees/` to a dedicated folder under `$TMPDIR`, because yarn 1 and vitest read `package.json` and `.yarnrc` in every parent folder and the sandbox denies those inside the repo ([research](https://github.com/Torfeltorfel/harness/blob/main/docs/research/sandcastle-seatbelt-yarn1.md)). The link still sits in the repo, so if lint, format, typecheck, tests or mutation testing (e.g. Stryker) glob the whole repo, add `.sandcastle/` to their ignores.
6. **Script.** Add `"sandcastle": "tsx .sandcastle/<main file>"` to `package.json`, with `tsx` as a devDependency if it isn't there.

7. **CI (optional, when the user wants agents started from GitHub).** Copy [`templates/agent.yml`](templates/agent.yml) to `.github/workflows/agent.yml` and adapt the marked lines: the AFK label, the Node version and the install with the project's package manager and cache. Then tell the user to create three repository secrets, all fine-grained and limited to this repo:
   - `CLAUDE_CODE_OAUTH_TOKEN` from `claude setup-token`.
   - `AGENT_ISSUES_TOKEN`: Issues read-only. It goes into the sandbox as `GH_TOKEN`.
   - `AGENT_PR_TOKEN`: Contents and Pull requests read/write. It stays on the host as `HOST_GH_TOKEN`. It can't be `GITHUB_TOKEN`, because PRs opened with that token don't trigger the project's CI.
   The workflow checks out without stored credentials, since the sandbox can read `.git/config`. `main` passes the host token only to its own `gh`, `git fetch` and `git push`. Don't rename `HOST_GH_TOKEN` to `GH_TOKEN`: Sandcastle fills empty `.sandcastle/.env` keys from the job's environment.

## Check

- `npx tsx .sandcastle/<main file> --dry-run` lists the next issue (or says there's nothing to do) without errors; this also checks that the native sandbox can start.
- The project's lint, typecheck and tests still pass.

Don't start a real run from this skill: the first one is the human's call. Done when both checks pass. Report the versions pinned, the commands you put in `INSTALL` and the checks line, and what the user must do next: fill `.sandcastle/.env`, label an issue `ready-for-agent`, run `npm run sandcastle`.

## Known gaps (from the pilot, harness#32)

- **Plugins in the sandbox:** native sandboxes hide `~/.claude`, so `main` installs the harness plugins inside the sandbox on start. This works in `seatbelt()`. If it ever fails, the agent stops as BLOCKED instead of working without the harness flow.
- **Worktree link:** a workaround until Sandcastle can set the worktree location (sandcastle#530). Session capture doesn't follow the link and fails the run, so `main` turns it off (`captureSessions: false`): no per-run usage stats or resume.
- **Claude Code's own files outside the worktree:** it keeps a temp dir at `/tmp/claude-<uid>` (owned by host sessions, so `EPERM` in the sandbox) and, inside a worktree, reads the main checkout's git-ignored `.claude/settings.local.json` and `CLAUDE.local.md`. `main` mounts a private `/tmp/sandcastle-<uid>-<repo>` as `CLAUDE_CODE_TMPDIR` and those local files read-only. Check the local files hold nothing secret before a run.
- **Claude Code's own sandbox:** `/setup:hooks` enables it in `.claude/settings.json`, but macOS can't nest Seatbelt, so inside `seatbelt()` Claude Code runs Bash without it. That is expected: Sandcastle is the containment layer here.

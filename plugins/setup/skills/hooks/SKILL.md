---
name: hooks
description: "Install the project's safety defaults: Claude Code's built-in Bash sandbox and safety hooks as-is, quality hooks adapted to the project's toolchain."
disable-model-invocation: true
---

# Safety defaults

Installs the standard safety defaults into the project's committed `.claude/settings.json`, so every project gets them without a decision: the built-in Bash sandbox, the safety hooks and the quality hooks. No verdict table here: these always go in.

The templates live next to this file:
- [`templates/hooks/`](templates/hooks/): hook scripts.
- [`templates/settings-hooks.json`](templates/settings-hooks.json): the `hooks` block that wires them up.
- [`templates/settings-sandbox.json`](templates/settings-sandbox.json): the `sandbox` block.

## Sandbox (copy as-is, then extend the allowlist)

Claude Code's built-in sandbox runs Bash inside the OS sandbox (Seatbelt on macOS, bubblewrap on Linux/WSL2): writes stay in the project and temp dirs, and network goes only to allowed hosts. `autoAllowBashIfSandboxed` lets sandboxed commands run without a permission prompt (the default is `false` since v2.1.324, so set it). It covers interactive sessions; unattended agents run in Sandcastle via `/setup:sandbox`.

- **Allowlist:** the template allows only the npm and yarn registries and GitHub. Add a domain only when the project needs it (its backend, other registries); a blocked request names the host. Never add a bare `*`.
- **Linux/WSL2:** needs `bubblewrap` and `socat` (`sudo apt-get install bubblewrap socat`). macOS needs nothing. If they're missing, say so; Claude Code then runs Bash unsandboxed.
- **Known misfits:** add them to `sandbox.excludedCommands` only if the project uses them: `docker *` (incompatible), and `gh` on macOS when it fails TLS. Jest needs `--no-watchman`. Tests or dev servers that listen on localhost need `sandbox.network.allowLocalBinding: true` on macOS.
- Hooks, Read/Edit/Write and MCP servers run outside the sandbox; the safety hooks below still guard those.

Check the current keys against the [sandboxing docs](https://code.claude.com/docs/en/sandboxing) when you install, not memory.

## Safety hooks (copy as-is)

- `guard-bash.sh` blocks `rm -r` on `/`, `~`, `$HOME` or `..`, and force-pushes to `main`/`master`.
- `protect-env.sh` blocks reading or editing `.env` and `.env.*`, but allows `.env.example`, `.env.sample` and `.env.template`.

Copy both scripts to `.claude/hooks/` and `chmod +x` them. They need `jq`. If `jq` is missing, say so; the hooks then skip their check and print a warning.

Protecting existing tests from being weakened is not in this standard set: it's an optional entry in [`setup/guardrails.md`](https://github.com/Torfeltorfel/harness/blob/main/setup/guardrails.md), judged per project.

## Quality hooks (adapt)

The template assumes Prettier and npm scripts named `typecheck` and `lint`. Read the project and change the commands to fit it:
- **Format on edit** (`PostToolUse`): the project's formatter on the edited file (e.g. `biome format --write`, `ruff format`). Never fails the edit.
- **Check before stopping** (`Stop`, `check-before-stop.sh`): the project's typecheck and lint commands, then the tests related to the files changed on the branch, so Claude can't report done on a red suite. The template uses `vitest related --run`; for Jest use `jest --findRelatedTests --passWithNoTests`, and for runners without a related mode run the full suite only if it takes a few seconds, else leave tests out. If a check fails, the script returns `{"decision":"block"}` with the last 150 lines of output, so Claude keeps working and sees the errors. After `MAX_RETRIES` (3) blocks in a row it lets Claude stop and warns the user, so an unfixable check can't loop. It runs in the tree Claude is in (the input's `cwd`), so worktrees are checked, not the main checkout. Set the `timeout` in `settings-hooks.json` (300 s) to fit the checks: a Stop hook that times out lets Claude stop.

If the project has no formatter, typechecker, linter or test runner yet, leave that part out, and point to `/engineering:wayfinder https://github.com/Torfeltorfel/harness/blob/main/setup/guardrails.md` to add the tool.

## Install

1. Merge the `hooks` and `sandbox` blocks into `.claude/settings.json`. Keep existing hooks and other keys, and union the allowlist with any domains already there. Don't add a hook twice if it's already there.
2. Test each hook once: pipe a sample JSON input into each script (e.g. `{"tool_input":{"command":"rm -rf ~"}}` must exit 2), and run the Stop script on the current code.
3. Test the sandbox after restarting the session: `/sandbox` shows no missing dependencies, a plain command (e.g. `ls`) runs without a prompt, `curl -sI https://example.com` is blocked, and the project's install, lint and test commands still pass sandboxed. Add any domain or exclusion they need, and nothing more.

Done when the hooks and sandbox are in `.claude/settings.json` and every check passes. Report which quality and test commands you chose, the domains and exclusions you added beyond the template, and any hook you left out.

# setup

Skills that set a repo up, each run once per project.

| Skill | What it does |
|---|---|
| `/setup:engineering` | Configures the repo for the `engineering` skills: issue tracker, triage labels, domain doc layout. Writes `docs/agents/*.md` and an `## Agent skills` block in `CLAUDE.md`. |
| `/setup:hooks` | Installs the safety defaults into `.claude/settings.json`: the built-in Bash sandbox with a small network allowlist, safety hooks (dangerous `rm`, force-push to main, `.env` files) and format-on-edit and check-before-stop (typecheck, lint, related tests), adapted to the project's tools. |
| `/setup:sandbox` | Sets up Sandcastle so unattended agents work `ready-for-agent` issues in a native sandbox (Seatbelt/bubblewrap), one branch and one open PR per issue: upstream `sandcastle init` plus the harness entry file and prompt. |
| `/setup:ts-deep-modules` | Wires dependency-cruiser into a TypeScript repo so each package under `src/packages/` is a deep module, importable only through its root entry-point files. Proves the rules fail on a deep import. |

CI practices and tools live in [`setup/guardrails.md`](../../setup/guardrails.md); edit that file to add one. To change the safety defaults, edit `skills/hooks/templates/`.

`/setup:engineering` started as a copy of [mattpocock/skills](https://github.com/mattpocock/skills) (MIT, see [`LICENSE-mattpocock`](LICENSE-mattpocock)).

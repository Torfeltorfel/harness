# harness

Reusable Claude Code plugins. Each project chooses its plugins in its committed `.claude/settings.json`.

> **Credit:** the `engineering` and `productivity` skills and `/setup:engineering` started as a copy of Matt Pocock's [mattpocock/skills](https://github.com/mattpocock/skills) (MIT, copied at commit `4ae2317`). This repo is my own setup built on that work and changes it freely; see the licenses in [`plugins/engineering/LICENSE-mattpocock`](plugins/engineering/LICENSE-mattpocock), [`plugins/setup/LICENSE-mattpocock`](plugins/setup/LICENSE-mattpocock) and [`plugins/productivity/LICENSE`](plugins/productivity/LICENSE).
>
> `/setup:create-verification-skill` and `/setup:maintain-verification-skill` are copied from Lauren Tan's [pstack](https://github.com/cursor/plugins/tree/main/pstack) (MIT, at `e8c120c`), adapted to Claude Code paths; see [`plugins/setup/LICENSE-pstack`](plugins/setup/LICENSE-pstack).

| Plugin | What it gives you |
|---|---|
| `engineering` | Engineering skills from [mattpocock/skills](https://github.com/mattpocock/skills/tree/main/skills/engineering) (MIT, at `4ae2317`), plus `worktree`, `proof` and `characterize`. Needs `setup` (run `/setup:engineering` once per repo) and `productivity`. |
| `productivity` | Productivity skills from [mattpocock/skills](https://github.com/mattpocock/skills/tree/main/skills/productivity) (MIT). Engineering skills call `grilling` from here. |
| `research` | `/office-hours`, `jobs-to-be-done`, `market-research`, `/mvp`, which write to `projects/<slug>/` |
| `setup` | `/setup:engineering` configures a repo for the engineering skills; `/setup:hooks` installs the safety defaults (built-in Bash sandbox and standard hooks); `/setup:sandbox` sets up Sandcastle for unattended agents; `/setup:ts-deep-modules` enforces deep-module package boundaries in TS repos; `/setup:create-verification-skill` and `/setup:maintain-verification-skill` generate and maintain a project skill that drives the real app |

## Install and set up

1. **Add the marketplace** (once per machine):

   ```bash
   claude plugin marketplace add Torfeltorfel/harness
   ```

2. **Enable the plugins in a project.** Add this to the project's committed `.claude/settings.json`, keeping only the plugins it needs (`engineering` needs `productivity` and `setup`):

   ```json
   {
     "extraKnownMarketplaces": { "harness": { "source": { "source": "github", "repo": "Torfeltorfel/harness" } } },
     "enabledPlugins": { "engineering@harness": true, "productivity@harness": true, "research@harness": true, "setup@harness": true },
     "outputStyle": "Concise"
   }
   ```

   Then start a new Claude Code session in the project and accept the prompt to install the plugins. Or install them by hand: `claude plugin install engineering@harness` (same for `productivity`, `research` and `setup`).

3. **Set up the repo** (once per project): run `/setup:engineering` in a session. It asks where issues live (GitHub, GitLab, local markdown or other) and the triage labels, then writes `docs/agents/*.md` and an `## Agent skills` block in `CLAUDE.md` that the other engineering skills read.

4. **Check it worked:** `/plugin` lists the plugins and their versions. Not sure which skill to use? See [Flow](#flow) for the whole map, or run `/ask-matt` for Pocock's flow.

**Update** to a new version: `claude plugin marketplace update harness`, then start a new session.

## Harness vs project

**Rule:** the harness holds what is the same in every project; the project holds what varies. Setup skills generate project files from harness templates, or run an upstream init and add a harness layer on top. The project commits and owns what is generated, so a harness update never changes a project silently: re-run the setup skill to pick it up.

| Harness (this repo) | Project |
|---|---|
| Skills, workflows and prompts | Project commands, paths and conventions (`CLAUDE.md`, `docs/agents/*.md`) |
| Setup skills and their templates | What they generate: `.claude/settings.json`, `.claude/hooks/`, `.sandcastle/`, `.claude/skills/verify-<app>/` |
| The guardrails list and its verdict triggers | The picks and their config (CI, lint rules, Stryker, …) |
| Safety defaults, incl. the default network allowlist | Extra allowlist domains the project needs |
| | Secrets (`.env`, `.sandcastle/.env`), check commands, labels, how many agents run in parallel |

**Update rule:** a PR that moves something across this line updates this table in the same PR.

## Flow

How the skills fit together: which comes when, which call which, and where the own skills sit next to Matt Pocock's. For the reasoning behind each step of Pocock's flow (when to branch, context hygiene, phase boundaries), run `/ask-matt`. This section adds what it can't know: the own skills and the call edges.

**Update rule:** a PR that adds, removes, renames or rewires a skill updates this section in the same PR.

Solid arrows are steps you take. Dashed arrows are calls a skill makes on its own. Own skills are **bold** in text and have a thick border in diagrams.

### Main flow: idea → ship

```mermaid
flowchart TD
  grill[grill-with-docs] --> multi{multi-session?}
  multi -- yes --> spec[to-spec] --> tickets[to-tickets]
  tickets --> impl[implement per ticket]
  tickets --> implspec[implement-spec]
  multi -- no --> impl
  impl -.-> tdd
  implspec -.-> tdd
  impl -.-> review[code-review]
  implspec -.-> review
  review -.-> proof:::own
  review --> pr
  pr -.-> proof
  pr --> retro
  classDef own stroke-width:3px
```

- A question that needs a runnable answer detours through `/handoff` → `/prototype` → `/handoff` before `to-spec`.
- **`worktree`** sets up an isolated checkout before feature work that shouldn't touch the current one.
- **`characterize`** pins existing behavior with characterization tests before a change touches untested code: before the `tdd` loop, or before the fix in `diagnosing-bugs`.
- **`proof`** fills evidence gaps (UI, React renders, library docs, logs) into `.git/proof/<branch>/<sha>/`; `pr` builds its Evidence section from that directory.

### On-ramps

```mermaid
flowchart LR
  triage --> impl[implement]
  bugs[diagnosing-bugs] --> fix[fix + regression test]
  wayfinder -.-> research
  wayfinder -.-> prototype
  wayfinder --> spec[to-spec]
  arch[improve-codebase-architecture] --> grill[grill-with-docs]
```

- `triage`: only for issues you didn't create; it produces agent-ready issues for `implement`.
- `wayfinder`: charts a map of decision tickets for foggy, multi-session work, then hands off at `to-spec`. Also runs [`setup/guardrails.md`](setup/guardrails.md).
- `improve-codebase-architecture`: finds deepening opportunities; picking one is an idea for `grill-with-docs`.

### Startup research (own plugin)

```mermaid
flowchart LR
  oh[office-hours]:::own --> jtbd[jobs-to-be-done]:::own
  oh --> mr[market-research]:::own
  mvp:::own -.-> research
  classDef own stroke-width:3px
```

Check-ins (`office-hours`) name the knowledge gaps; `jobs-to-be-done` and `market-research` fill them; `mvp` cuts an idea down to one feature. All write to `projects/<slug>/`.

### Setup (once per repo)

Setup skills write files the project then owns; see [Harness vs project](#harness-vs-project).

- `/setup:engineering` (from Pocock's setup skill, made own): issue tracker, triage labels, domain docs.
- **`/setup:hooks`**: safety defaults: the built-in Bash sandbox and the standard Claude Code hooks.
- **`/setup:sandbox`**: Sandcastle for unattended agents: each `ready-for-agent` issue runs in a native sandbox on `agent/<issue#>` and ends as an open PR. Only when the guardrails verdict is **now**.
- **`/setup:ts-deep-modules`**: dependency-cruiser boundaries for deep-module packages; calls `codebase-design`.
- `/setup:create-verification-skill` (from pstack): generates `.claude/skills/verify-<app>/`, a project skill that launches and drives the real app and captures evidence, with a feature map. `/setup:maintain-verification-skill` re-checks the map against source and the live app and ships one PR of fixes.
- **Guardrails**: `/engineering:wayfinder https://github.com/Torfeltorfel/harness/blob/main/setup/guardrails.md`.

### Call edges

Who calls whom without you typing it. A call only works when the target is model-invoked.

| Caller | Calls |
|---|---|
| `implement`, `implement-spec` | `tdd`, `code-review` |
| `code-review` | **`proof`** |
| `pr` | **`proof`** |
| `tdd` | `codebase-design` |
| `improve-codebase-architecture` | `codebase-design`, `domain-modeling`, `grilling` |
| `wayfinder` | `prototype`, `research` |
| `grill-me` | `grilling` |
| `retro` | `writing-for-agents` |
| **`proof`** (library behaviour) | `research` |
| **`mvp`** | `research` |
| **`setup:ts-deep-modules`** | `codebase-design` |

### All skills

**User** = only you can start it (`/name`). **Model** = the agent or another skill can start it too.

| Skill | Invoked | Origin | For |
|---|---|---|---|
| `engineering:ask-matt` | user | Pocock | Which Pocock skill now? |
| `engineering:grill-with-docs` | user | Pocock | Sharpen an idea by interview; keeps `GLOSSARY.md` and ADRs |
| `engineering:to-spec` | user | Pocock | Turn the conversation into a spec |
| `engineering:to-tickets` | user | Pocock | Split a spec into tracer-bullet tickets with blocking edges |
| `engineering:implement` | user | Pocock | Build one ticket or a small change |
| `engineering:implement-spec` | user | Pocock | Build a whole spec with parallel sub-agents |
| `engineering:tdd` | model | Pocock | Red-green slices at agreed seams |
| `engineering:code-review` | model | Pocock, extended | Standards + Spec review; calls `proof` |
| `engineering:pr` | model | Pocock, extended | PR body; Evidence from `proof` |
| `engineering:retro` | user | Pocock | Improve the environment after a session |
| `engineering:triage` | user | Pocock | Turn incoming issues into agent-ready ones |
| `engineering:diagnosing-bugs` | model | Pocock | Hard bugs: tight loop first, then fix |
| `engineering:wayfinder` | user | Pocock | Map of decision tickets for foggy, multi-session work |
| `engineering:improve-codebase-architecture` | user | Pocock | Find deepening opportunities |
| `engineering:codebase-design` | model | Pocock | Deep-module vocabulary; design-it-twice |
| `engineering:domain-modeling` | model | Pocock | Glossary and ADRs |
| `engineering:prototype` | model | Pocock | Throwaway code for one design question |
| `engineering:research` | model | Pocock | Primary-source research into a Markdown file |
| `engineering:wizard` | model | Pocock | Bash wizard for steps only a human can do |
| **`engineering:worktree`** | model | own | Isolated worktree for JS/TS/Node |
| **`engineering:proof`** | model | own | Fill evidence gaps for a PR |
| **`engineering:characterize`** | model | own | Pin existing behavior before changing untested code |
| `productivity:grilling` | model | Pocock | The interview primitive |
| `productivity:grill-me` | user | Pocock | Stateless grilling, no repo |
| `productivity:handoff` | user | Pocock | Portable hand-off file |
| `productivity:teach` | user | Pocock | Learn a concept over sessions |
| `productivity:to-questionnaire` | user | Pocock | Questionnaire for someone else's knowledge |
| `productivity:wait-what` | user | Pocock | Re-explain a message that didn't land |
| `productivity:writing-for-agents` | model | Pocock | How to write skills and agent docs |
| **`research:office-hours`** | model | own | Startup check-in, next steps |
| **`research:jobs-to-be-done`** | model | own | Find what the user is trying to achieve |
| **`research:market-research`** | model | own | Sourced startup research |
| **`research:mvp`** | user | own | Cut an idea to one feature, MVP brief |
| `setup:engineering` | user | Pocock, made own | Configure a repo for the engineering skills |
| **`setup:hooks`** | user | own | Safety defaults: Bash sandbox and standard hooks |
| **`setup:sandbox`** | user | own | Sandcastle factory: one PR per `ready-for-agent` issue |
| **`setup:ts-deep-modules`** | user | own | Deep-module package boundaries in TS |
| `setup:create-verification-skill` | user | pstack | Generate a project skill that drives the real app |
| `setup:maintain-verification-skill` | user | pstack | Keep that skill and its feature map honest |

## Output style

The project snippet above sets `outputStyle: Concise`, which leads with the result and drops preamble, narration and recaps.

- Needs Claude Code v2.1.237+. The value is case-sensitive: `concise` silently falls back to Default.
- `/output-style` and `/config` write to `.claude/settings.local.json`, which then wins over the project setting.

## Tooling

[`setup/guardrails.md`](setup/guardrails.md): CI practices and tools for projects, grouped by type, with lint rules in [`setup/lintRules.md`](setup/lintRules.md) and optional hooks such as [`setup/protect-tests/`](setup/protect-tests/README.md). Run `/engineering:wayfinder https://github.com/Torfeltorfel/harness/blob/main/setup/guardrails.md` in a project to pick and set up what it needs now.

## Experimenting with harness changes

Work on an `experimental` branch in `~/Coding/harness`; `main` is what every project gets.

1. **Iterate in one session.** Load the plugin straight from the working copy (whatever branch is checked out); nothing is installed and other projects stay on `main`. Restart the session to pick up edits.

   ```bash
   claude --plugin-dir ~/Coding/harness/plugins/engineering
   # or all plugins: claude --plugin-dir ~/Coding/harness/plugins
   ```

2. **Live with it in one project.** Push the branch and pin that project to it in `.claude/settings.local.json` (not committed), then run `claude plugin marketplace update harness`:

   ```json
   {
     "extraKnownMarketplaces": {
       "harness": { "source": { "source": "github", "repo": "Torfeltorfel/harness", "ref": "experimental" } }
     }
   }
   ```

3. **Ship it.** Merge into `main`, bump the plugin version, push, and run `claude plugin marketplace update harness` in other projects.

Installed plugins are cached by version: bump it (e.g. `0.4.0-exp.1`) on every pushed experimental change so updates are picked up and `/plugin` shows which build is running. Changes proposed by `/retro` go to `experimental` first.

Rule: workflows and skills go in plugins. Project commands, paths and conventions stay in the project. The full line is in [Harness vs project](#harness-vs-project).

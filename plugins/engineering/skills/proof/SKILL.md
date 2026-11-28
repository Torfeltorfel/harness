---
name: proof
description: "Fill evidence gaps for a change and store the evidence for its PR. Use when code-review or pr calls it, when the user asks to prove or show that a change works, or when a change touches UI, React render behaviour, library behaviour, or a bug seen in logs."
---

Collect the **evidence** a change needs beyond its tests, and store it where `pr` picks it up. Tests that already prove the change are the proof: reference them, add nothing.

## Steps

### 1. Pin the change

- Fixed point: the one the caller passed, else the merge-base with the default branch. Diff: `git diff <fixed-point>...HEAD`.
- Spec: the one the caller passed, else issue references in the commit messages.
- Evidence directory: `$(git rev-parse --git-common-dir)/proof/<branch>/<head-sha>/`. It lives outside the working tree, is shared by all worktrees of the repo, and its name says which commit the evidence belongs to. Delete the other `<head-sha>` directories of this branch.

### 2. Apply every rule

Check each rule against the diff, top to bottom. Several can apply. Read a reference file only when its rule applies.

| When | Do |
|---|---|
| Tests in the diff cover the behaviour | List them in `tests.md`: test name and rerun command. No rerun. |
| The diff touches UI (components, styles, pages) | [`references/ui.md`](references/ui.md) |
| The diff changes React render behaviour (effects, context values, memoization, state placement) | [`references/react-renders.md`](references/react-renders.md) |
| The fix or workaround relies on how a library behaves | [`references/docs.md`](references/docs.md) |
| The bug was found in logs or production | [`references/logs.md`](references/logs.md) |

Each rule writes its own file into the evidence directory, named in its reference. Markdown files open with the rerun command or link and one line on what it shows, with long output in `<details>`.

When evidence can't be produced (no running app, no login, no access), add a line to `not-proven.md` with what and why, and move on. A gap stated plainly is evidence too; never fill it with a description of what would have happened.

Done when every rule has been checked, and each rule that applied has an evidence file or a line in `not-proven.md`. Report to the caller in one line: the rules that applied, plus the number of gaps.

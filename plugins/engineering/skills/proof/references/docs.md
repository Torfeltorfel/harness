# Library behaviour

**Proves:** that the fix or workaround matches how the library is documented to behave, in the installed version.

**Produce:**
- Installed version: `npm ls <lib>` (or the lockfile, or the ecosystem's equivalent).
- Call the Skill tool with `research`. Pass the question (what the change relies on the library doing), the library and its installed version, and the save path: `docs.md` in the evidence directory. Wait for its result before writing anything else to `docs.md`.
- Keep from its findings only what bears on the change: the exact page or line at the installed version's tag, and the one or two sentences that matter.
- When the docs are silent or unclear: a minimal repro script that shows the behaviour, run against the installed version, with its output in `docs.md`.

**Pin:** the version in every link and every repro (link to the version's docs or tag, not `latest` or `main`).

**Limit:** when docs and the repro disagree, the repro wins; say so in `docs.md`. A sandbox or playground shows the cause but doesn't prove the fix in this codebase.

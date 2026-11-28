# Library behaviour

**Proves:** that the fix or workaround matches how the library is documented to behave, in the installed version.

**Produce:**
- Installed version: `npm ls <lib>` (or the lockfile, or the ecosystem's equivalent).
- Official source only: the library's own docs, changelog, or source at the installed version's tag. Link the exact page or line and quote the one or two sentences that matter.
- When the docs are silent or unclear: a minimal repro script that shows the behaviour, run against the installed version, with its output saved to `docs-<lib>.txt`.

**Pin:** the version in every link and every repro (link to the version's docs or tag, not `latest` or `main`).

**Limit:** when docs and the repro disagree, the repro wins; say so in `proof.md`. A sandbox or playground shows the cause but doesn't prove the fix in this codebase.

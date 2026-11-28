---
name: characterize
description: "Pin down what existing code does today with characterization tests, before changing it. Use before a feature, fix or refactor touches code without meaningful tests, or when the user mentions characterization tests, golden master or approval tests."
---

A **characterization test** records what the code does today, bugs included, so a change can't alter behavior unnoticed (Michael Feathers, *Working Effectively with Legacy Code*). It goes green on the first run; its job is to go red when behavior drifts. Run this before the change: before the `tdd` loop for a feature, or before the fix in `diagnosing-bugs` Phase 5.

When exploring the codebase, read `GLOSSARY.md` (if it exists) so test names match the domain language.

## Steps

### 1. Scope

List the **change points**: the functions and modules the planned change touches, plus their direct callers. Scope stays there, never the whole file or codebase.

Check whether meaningful tests already pin the behavior at each change point. If every change point is covered, or the change is trivial, say so in one line and stop.

Done when every change point is listed as covered or uncovered.

### 2. Preserve-list

For each uncovered change point, write the behavior that must survive the change, as behavior a caller sees ("discounts for X stay the same"), not as test locations.

Done when every uncovered change point has an entry, or "nothing to preserve".

### 3. Intended or bug?

For behavior that looks accidental (odd edge cases, inconsistent results, silent failures), ask the user, one question at a time: intended or bug? Record each answer next to the entry.

- **Intended**: pin it.
- **Bug**: leave it out of the tests and list it as a follow-up ticket. Fixing it is separate work, unless the fix is the planned change.
- **Unknown**: pin it and mark it *unconfirmed*, so the change keeps today's behavior.

Done when every suspicious entry has an answer.

### 4. Seams

Propose the narrowest public seam that covers each preserve-list entry, with a one-line note on what it catches and misses. Confirm the seams with the user before writing tests.

Choose the form per seam:

- **Example tests**: a handful of inputs whose outputs you can assert as literals. The default.
- **Golden master**: many input combinations, or output too large to assert by hand, or code too tangled to reason about. See [`references/golden-master.md`](references/golden-master.md).

### 5. Write and prove

For each seam:

1. Run the current code on the input and write the observed output into the test as a literal. Today's output is the source of truth here.
2. Mark the test as a characterization test: `characterization` in the test name, tag or file name, so it can later be replaced by a test of intended behavior.
3. Run it: it goes green on unchanged code. If it fails or flickers, the test is wrong or the output is non-deterministic; fix the test, never the code.
4. Prove it can go red: make a small temporary change at the change point, watch the test fail, revert, and `git diff` to confirm the revert is clean.

Done when every preserve-list entry has a green test that has gone red once.

### 6. Hand back

Report in a short block:

- tests written, with the command that runs them
- the preserve-list, with *unconfirmed* entries marked
- bugs found, as follow-up tickets
- change points left uncovered, and why

During the change, the characterization tests stay as written. A test that goes red is either a regression or an intended behavior change; update it only after the user approves that specific change.

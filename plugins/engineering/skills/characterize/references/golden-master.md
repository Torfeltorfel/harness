# Golden master

Run many real inputs through the current code, save the outputs as approved files, and diff after every change. It needs no understanding of what the code should do, only of what it does. Same idea as approval testing (ApprovalTests) and snapshot testing; use the test runner's snapshot or approval support where it has one.

## Inputs

Coverage comes from the inputs, so pick them for breadth:

- real data: recorded requests, log entries, production fixtures (redact personal data and secrets first)
- generated combinations of the parameters that drive branches
- a few hand-picked cases only as a supplement

Report the input set and how it was built, so the user can judge what it misses.

## Determinism

Scrub everything that changes between runs before saving outputs:

- pin time and seed random number generators
- replace generated IDs and timestamps with stable placeholders
- sort collections whose order isn't part of the behavior
- isolate the filesystem and network

Run the suite twice on unchanged code. Both runs match the approved files exactly, or the scrubbing isn't done.

## Approving diffs

- Commit the approved files next to the test, marked as characterization output.
- Every diff after a change is explained line by line: regression, or intended change the user approved.
- Approve only the intended lines. Regenerate approved files only after every remaining diff is explained.

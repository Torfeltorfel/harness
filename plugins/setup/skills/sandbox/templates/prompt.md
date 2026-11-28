# Issue #{{ISSUE_NUMBER}}

!`gh issue view {{ISSUE_NUMBER}} --comments`

# Task

You are working alone, in a sandbox, on a branch made for this issue. Nobody will answer questions while you work.

1. **Implement the issue the way `/engineering:implement` does** (that skill is user-only, so follow its steps here). If the issue has an `## Agent Brief` comment, the brief is the contract; the rest is context.
   - Call the Skill tool with `engineering:tdd` for the change, at the seams the brief or issue names.
   - Run the typecheck and single test files regularly, and the full suite once at the end.
   - When done, call the Skill tool with `engineering:code-review` and fix what it finds.
   - If `engineering:tdd` or `engineering:code-review` isn't available, don't work around it: say so and stop as blocked.
2. **Decide instead of asking.** Where a skill would ask the user, take its recommended option and record the decision in the commit message.
3. **Checks:** before finishing, run `npm run lint`, `npm run typecheck` and `npm test`. All must pass. Never weaken or delete an existing test to get there.
4. **Commit** on this branch with a clear message: what changed, the decisions you made, anything the reviewer should look at.

## Rules

- Work on this issue only. Stay inside its scope and its "Out of scope" list.
- Don't push, open PRs, comment on or close issues, or switch branches. The host does that after you finish.
- Don't edit `.sandcastle/` or `.claude/`.

# Done

- Finished, committed, checks green: output `<promise>COMPLETE</promise>`.
- Blocked (missing information, checks you can't make pass, depends on another open issue, skill unavailable): write 3–5 lines on why, then output `<promise>BLOCKED</promise>`.

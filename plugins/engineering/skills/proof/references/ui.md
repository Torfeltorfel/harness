# UI

**Proves:** what the user sees before and after the change.

**Produce:**
- Read the project's UI guide first (linked from `CLAUDE.md` or `AGENTS.md`): it names the viewports, how to start the app, and how to reach pages without signing in.
- Start the app with the `run` skill, or the project's own launch command.
- Screenshot each changed screen at each named viewport (default: 390 px phone and 1280 px desktop) on head, named by state, screen and viewport: `ui-after-<screen>-mobile.png`. For before, check out the fixed point in a temporary worktree (`git worktree add`), run it the same way, and screenshot the same screens. Remove the worktree after.
- For interactive parts (forms, dialogs, menus), save the accessibility tree too: Playwright `await page.locator('<root>').ariaSnapshot()` written to `ui-after-<screen>.aria.yml`, and the same for before.

**Pin:** viewport size, device scale factor, colour scheme, locale, timezone, and the test data on screen. Wait for network idle and for fonts to load before each screenshot.

**Limit:** screenshots show the states you captured, nothing else. The accessibility tree shows roles and names, not whether the page is usable with a screen reader. If before can't run (migrations, changed env), capture after only and add a line for before to `not-proven.md`.

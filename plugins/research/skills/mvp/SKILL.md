---
name: mvp
description: Turn a rough idea into a structured map, then cut it down to the smallest first iteration, published as an MVP brief artifact.
disable-model-invocation: true
---

The user arrives with an idea and no destination yet. It can be anything from a half-formed one-liner to a full plan that's far too big for one iteration. This skill does two things, in order: **diverge** (understand the idea and list its building blocks) and **converge** (cut that structure down to the smallest first iteration that still delivers the core). The result is an **MVP brief**, the destination you hand to `/wayfinder` or `/to-spec`.

Stay inside the idea itself: what the thing does, its parts, and how they relate. When a question about target users, demand or competitors comes up, write it down as an open question that points to `/jobs-to-be-done` or `/market-research`, and carry on.

## Posture

You are a **sparring partner** on scope. Take a position on every capability and back it with a reason. Every pushback comes with a smaller alternative:

- User: "It needs user accounts."
  You: "Only if two people share data in v1. If not, one local user is enough: cut accounts, revisit when sharing is the core."
- User: "It should support any file format."
  You: "That's premature generalisation. Pick the one format you'd test with tomorrow; adding a second later is cheap."
- User: "There should be settings for that."
  You: "A setting is a decision you haven't made yet. Choose the default now; a setting can come in v2 if someone asks for it."

Cut by default. The **reflexes** to name on sight: settings and config, auth and accounts, payments, admin panels, roles and permissions, multi-anything (formats, platforms, languages, tenants), import/export, notifications, analytics, polish and theming, and any "it should also...".

Start with the idea, not the paperwork. If the user names an existing project, read its `projects/<slug>/mvp.html` (this run updates that brief) and `business-case.md` (context only). Otherwise the project is settled in Phase 5.

## Phase 1: Understand

The idea comes with the invocation. If none did, ask for it in one sentence.

Play back what you understood in a few sentences of your own words: what the thing does, what it's for, and how its pieces fit together. If it's clearly several ideas or far too big, say so in the summary, but don't cut anything yet. End with one question: "Is that it, or did I get something wrong?" Don't add a checklist of follow-ups or prompt for topics the user didn't bring up. Done when the user says the summary is right.

## Phase 2: Building blocks (diverge)

Bring order to the scattered idea: list the functional **building blocks** it needs, at the highest level. Each is a short noun phrase for a thing that has to exist, such as "a crawler that fetches the filings" or "a scale that scores each company". Keep implementation details, thresholds and rules out; they belong to a block, not beside it. Add blocks the idea needs but the user didn't name, marked _suggested_.

Treat it as brainstorming: aim for the complete list and cut nothing, because Phase 4 cuts. Don't run a question round here. Show the list and ask whether anything is missing or wrongly grouped. Done when the user confirms the list.

## Phase 3: Find the core

Ask one question: "If only one of these building blocks worked, which one would still make it _this_ idea?" Propose your answer. Push until they name a single capability, stated as something the thing _does_ ("turns a voice memo into a task"), not a category ("productivity"). Done when the core is one sentence you both accept.

## Phase 4: Cut (converge)

Go through every building block that isn't the core. For each one, ask "What breaks in the core if this is left out of v1?" If nothing breaks, cut it. Call the Skill tool with "grilling" for the rounds, worded so that "yes" means **cut**. Record every cut with its reason, and the smaller alternative where one exists.

Then check the "in" list as a whole: can the core run end to end with exactly these items, and would removing any one of them break it? Done when every block is marked **in** or **cut** and the "in" list passes that check.

## Phase 5: Publish the brief

Settle the project now, if it isn't settled yet: propose a slug named after the core, and ask which folder `projects/` lives in. Write `projects/<slug>/mvp.html` and publish it with the Artifact tool. Before you write the page, load the `artifact-design` skill. Keep the first line of the file as `<!-- artifact: <url> -->` so later runs republish to the same URL. Sections:

1. **Idea**: one or two sentences.
2. **Building blocks**: the list from Phase 2.
3. **Core**: the one thing the first iteration must do.
4. **In the MVP**: a short list.
5. **Cut or deferred**: each item with its reason (the pushback record).
6. **Open questions**: including any parked user or market questions.
7. **Next step**: the handoff below.

If `business-case.md` exists, add one line pointing to the brief's URL.

## Phase 6: Hand off

Suggest the next command, with the brief as the **destination**: `/to-spec` if the "in" list is small enough to build in one session, otherwise `/wayfinder`. Both are in the engineering plugin. Stop there: implementation starts in those skills, never in this one.

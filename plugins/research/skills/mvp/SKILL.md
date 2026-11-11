---
name: mvp
description: Turn a rough idea into a list of building blocks, then cut it down to one feature, published as an MVP brief artifact.
disable-model-invocation: true
---

The user arrives with an idea and no destination yet. It can be anything from a half-formed one-liner to a full plan that's far too big for one iteration. This skill does two things, in order: **diverge** (understand the idea and list its building blocks) and **converge** (cut it down to one feature: the smallest first iteration that still makes it this idea). The result is an **MVP brief**, the destination you hand to `/wayfinder` or `/to-spec`.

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

Start with the idea, not the paperwork. If the user names an existing project, read its `projects/<slug>/mvp.html` (this run updates that brief) and `business-case.md` (context only). Otherwise the project is settled in Phase 4.

## Phase 1: Understand

The idea comes with the invocation. If none did, ask for it in one sentence.

Play back what you understood in a few sentences of your own words: what the thing does, what it's for, and how its pieces fit together. If it's clearly several ideas or far too big, say so in the summary, but don't cut anything yet. End with one question: "Is that it, or did I get something wrong?" Don't add a checklist of follow-ups or prompt for topics the user didn't bring up. Done when the user says the summary is right.

## Phase 2: Building blocks (diverge)

Bring order to the scattered idea: list the functional **building blocks** it needs, at the highest level. Each is a short noun phrase for a thing that has to exist, such as "a crawler that fetches the filings" or "a scale that scores each company". Keep implementation details, thresholds and rules out; they belong to a block, not beside it. Add blocks the idea needs but the user didn't name, marked _suggested_.

Treat it as brainstorming: aim for the complete list and cut nothing, because Phase 3 cuts. Don't run a question round here. Show the list and ask whether anything is missing or wrongly grouped. Done when the user confirms the list.

## Phase 3: Scope (converge)

The MVP is **one feature**: the single capability that still makes it _this_ idea, together with everything it absolutely needs to happen. Pick it from the building blocks yourself and sketch it in two parts, shown together:

- **The feature**: one sentence for what it _does_ ("turns a voice memo into a task", not "productivity"), then the few pieces it can't run without, each in one line, as parts of that feature rather than separate features.
- **Out of scope**: every other building block, each with a one-line reason and the smaller stand-in where there is one ("no universe list: pass tickers by hand").

Choose the novel or riskiest capability: the one nobody already gives the user and that might not work. If the sentence needs an "and" to join two capabilities that would each work alone, it's two features; keep one. Keep it a sketch, not a question round: one pass, then ask whether the split is right. Done when the user accepts it.

## Phase 4: Research the open questions

Settle the project now, if it isn't settled yet: propose a slug named after the feature, and ask which folder `projects/` lives in.

List the open questions the scoping raised and sort them:

- **Answerable from sources or public data**: does the core assumption hold, can the key piece be built with the tools named, are the numbers in the idea sensible. Call the Skill tool with "engineering:research" to investigate them in the background, saving the findings to `projects/<slug>/research-<topic>.md`.
- **About users, demand or competitors**: point them to `/jobs-to-be-done` or `/market-research`; don't research them here.
- **Only building or using it can answer**: they stay open.

When the findings come back, show the user what they change and revise the feature with them: a finding that overturns a threshold, a tool or a section of the feature goes into v1, not into a footnote. Done when the user accepts the revised feature.

## Phase 5: Publish the brief

Write `projects/<slug>/mvp.html` and publish it with the Artifact tool. Before you write the page, load the `artifact-design` skill. Keep the first line of the file as `<!-- artifact: <url> -->` so later runs republish to the same URL. Write it for a reader who wasn't in the conversation: describe the thing, don't replay the session (no phase lists, no in/out markers, no "we agreed"). Sections:

1. **What this is**: a short description of the whole idea and what it's for.
2. **v1**: the first version, described as a product: what it does, how it works step by step, and what you get out of it.
3. **Broader scope**: where the idea can go after v1. Summarise the other building blocks and ideas as later features, grouped where they belong together, each with a line on what it adds and why it waits.
4. **Open questions**: what research couldn't settle, plus any parked user or market questions. Link the research files.
5. **Next step**: the handoff below.

If `business-case.md` exists, add one line pointing to the brief's URL.

## Phase 6: Hand off

Suggest the next command, with the brief as the **destination**: `/to-spec` if the feature is small enough to build in one session, otherwise `/wayfinder`. Both are in the engineering plugin. Stop there: implementation starts in those skills, never in this one.

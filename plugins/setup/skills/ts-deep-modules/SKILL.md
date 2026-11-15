---
name: ts-deep-modules
description: Wire dependency-cruiser into a TypeScript repo so each package is a deep module, reachable only through its entry-point files.
disable-model-invocation: true
---

# TS Deep Modules

Make every package in this repo a **deep module**: a lot of behaviour behind a small interface. A package's public surface is its **entry points** (the files at the package root); everything in its subfolders is hidden. You install [dependency-cruiser](https://github.com/sverweij/dependency-cruiser) with rules that make the entry points the only way in, then prove the rules bite.

Call the Skill tool with `engineering:codebase-design` and use its vocabulary (deep module, interface, seam, depth) throughout.

## The shape this enforces

```
src/packages/
  <name>/
    index.ts        ← an entry point (public). Import this from outside.
    client.ts       ← another entry point. Packages may expose SEVERAL.
    lib/            ← implementation: hidden from outside, free to import each other.
    tests/          ← co-located tests + fixtures (a subfolder, so private).
```

Public vs private is decided by **depth**. Root files are entry points; anything in any subfolder is private. `lib/` and `tests/` are the convention, but the rule hardcodes neither, so a new folder never needs a config change and adding an entry point is just adding a root file. Packages are **flat**: one tier under the root; internals may nest as deep as you like, but a package never contains another package.

Four rules, all `error`:

1. **Entry-point boundary**: code outside a package (app code or another package) imports only that package's entry points.
2. **Intra-package freedom**: a package's own files import each other freely.
3. **Tests through the entry points**: files under `<pkg>/tests/` import any package's entry points and their own `tests/` fixtures, and nothing in any package's subfolders, their own included. Cross-package integration tests are fine.
4. **No cycles.**

**Several small entry points over one barrel.** Every root file is public, so a package exposes `index.ts`, `client.ts`, `server.ts` rather than funnelling a whole subtree through one giant `index.ts`.

Layering (which packages may depend on which) is a separate concern, left as a commented stub in the config.

## Steps

### 1. Detect the environment

- **Package manager**: `pnpm-lock.yaml` → pnpm, `yarn.lock` → yarn, `bun.lockb`/`bun.lock` → bun, else npm. Use it for every command below.
- **Packages root**: `src/packages` if `src/` exists, else `packages`. If the repo already has a different obvious convention, confirm with the user.
- **Existing config**: if a `.dependency-cruiser.*` file exists, merge the rules and options into it and tell the user what you added.

**Done when:** package manager, packages root and existing-config status are all known.

### 2. Install dependency-cruiser

dependency-cruiser parses `.ts` only through a `typescript` it supports (`depcruise --info` lists the range). Without one it cruises **0 modules** and reports green on anything, so pin `typescript` into that range if the repo's is missing or too new.

**Done when:** `dependency-cruiser` is in `devDependencies` and `depcruise --info` shows typescript ✔.

### 3. Write the config

Copy [`dependency-cruiser.config.cjs`](dependency-cruiser.config.cjs) to the repo root as `.dependency-cruiser.cjs` (`.cjs` so `module.exports` works in `"type": "module"` repos). Set `PACKAGES_ROOT`; the rules are path-depth based and extension-agnostic, so nothing else changes. Keep the `$1` back-references as they are: they are what let a package reach its own internals while outsiders can't, so per-package rules would be a regression.

**Done when:** `.dependency-cruiser.cjs` has the correct `PACKAGES_ROOT` and all five forbidden rules (the four above, with the tests rule split into `tests-through-entrypoints` and `tests-folder-is-private`).

### 4. Wire it into the checks

- Add a `lint:boundaries` script: `depcruise <packages-root>` (or `depcruise src`).
- Fold it into the umbrella check that already runs typecheck (`check` / `ci` / `validate`). Leave `tsconfig` and path aliases as they are.
- With no umbrella script, add `lint:boundaries` alone and tell the user to put it in CI.

**Done when:** `lint:boundaries` runs as part of the same command as typecheck.

### 5. Scaffold the example package

Create a committed `<packages-root>/example/` as a copy-me template:

- `index.ts`: an entry point exporting one function that delegates to `lib/impl.ts`, so the package is visibly *deep*, not a pass-through.
- `lib/impl.ts`: the hidden implementation.
- `tests/example.test.ts`: imports only `../index` and asserts against the public function.

Tell the user it is a starter to copy or delete.

**Done when:** the example exposes its behaviour through a root entry point and hides `impl` in a subfolder.

### 6. Prove the rules bite

A config that stays green on a violation is worthless, so this is the skill's completion criterion.

1. Run `lint:boundaries`: **green** on the clean example, with a non-zero "modules cruised" count.
2. Add a deep import to `tests/example.test.ts` (e.g. `import { thing } from "../lib/impl"`). Run again: **red** with `tests-through-entrypoints`.
3. Revert it. Run again: **green**.

**Done when:** you observed green, red on the deep import, green. If step 2 stays green, the rules are miswired: fix before finishing.

### 7. Document the convention

Write `<packages-root>/README.md`, next to the packages it governs: the copy-me layout (entry points at the root, `lib/`, `tests/`), the four rules in one paragraph each ("import only through a package's entry points" leads), how to run `lint:boundaries`, and an explicit preference for several small entry points over a barrel that re-exports a whole subtree.

Then add a context pointer from the repo's agent-instructions file (`CLAUDE.md`, else `AGENTS.md`, creating `AGENTS.md` if neither exists), e.g. `Packages are deep modules: see [src/packages/README.md](./src/packages/README.md) before adding or importing one.` This is how an agent discovers the boundary instead of tripping over it.

**Done when:** `<packages-root>/README.md` exists and states the barrel preference, and `CLAUDE.md`/`AGENTS.md` links to it.

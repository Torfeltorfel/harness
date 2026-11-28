# Yarn 1 inside Sandcastle's `seatbelt()` sandbox

Researched 2026-11-28 against Yarn classic at tag [`v1.22.22`](https://github.com/yarnpkg/yarn/tree/v1.22.22) (commit `740c38c`), Sandcastle at tag [`v0.14.1`](https://github.com/mattpocock/sandcastle/tree/v0.14.1) (commit `d4e7a30`, the version installed in croissant), the classic.yarnpkg.com docs source ([`yarnpkg/website`](https://github.com/yarnpkg/website)), `nodejs/docker-node` `main`, and probes run on macOS with Node 26.13.1 and Homebrew yarn 1.22.22. Yarn line links point to `src/` (Flow source). The Homebrew build runs the same code bundled into `lib/cli.js`.

## Question

How do we make Yarn 1 work inside Sandcastle's macOS `seatbelt()` sandbox, so an unattended Claude Code agent can run `yarn install --frozen-lockfile`, `yarn lint`, `yarn typecheck` and `yarn test --run` in a Sandcastle worktree of croissant?

## Short answer

**Recommended fix: keep the worktrees outside your home directory.** Make `.sandcastle/worktrees` a symlink to a dedicated, otherwise empty directory under `$TMPDIR`. `.sandcastle/main.ts` can create it before calling `run()` (snippet below). No yarn flags, wrappers or mounts are needed, and it covers every yarn invocation, including the ones the agent types itself.

Why:
- **The cause isn't yarn-specific.** Seatbelt lets the sandbox see that a file exists anywhere, but it denies reading the file. Yarn 1 walks every ancestor of the cwd and reads any `.yarnrc`, `.npmrc` or `package.json` it finds there. The worktree sits at `~/Coding/croissant/.sandcastle/worktrees/<branch>`, so the walk reaches `~/Coding/croissant/package.json` (the main checkout) and `~/.yarnrc`, and both reads fail with `EPERM`.
- **Vitest has the same problem.** Its bundled module resolver also walks up to `~/Coding/croissant/package.json`. That makes `vitest --run` exit 1 even after yarn itself was fixed in place.
- **Moving the worktree removes every such ancestor at once.** Node reports `process.cwd()` as the real path, so every tool walks up the `$TMPDIR` path, and no `package.json` or rc file lives there.

**Verified empirically.** All four commands exit 0 in a seatbelt sandbox whose worktree is reached through a symlinked `.sandcastle/worktrees` (32 test files and 233 tests pass). The test used a clone placed at `~/Coding/croissant/.sandcastle/logs/clone`, so the clone had the same ancestors as the real repo.

Two caveats are **not verified** yet (see open questions):
- Sandcastle may fail to capture Claude's session file when the worktree path is a symlink.
- A full `run()` with a real agent hasn't been tested.

```ts
// .sandcastle/main.ts, before run(): worktrees outside $HOME (yarn 1 and vitest
// read package.json/.yarnrc in every parent dir, which seatbelt() denies).
import { lstatSync, mkdirSync, realpathSync, rmdirSync, symlinkSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, join } from 'node:path'

const worktrees = '.sandcastle/worktrees'
// Dedicated dir: Sandcastle deletes any non-worktree dir it finds in here (#530).
const target = join(realpathSync(tmpdir()), 'sandcastle-worktrees', basename(process.cwd()))
mkdirSync(target, { recursive: true })
let linked = false
try { linked = lstatSync(worktrees).isSymbolicLink() } catch {}
if (!linked) {
  try { rmdirSync(worktrees) } catch {} // only succeeds if empty; else symlinkSync throws EEXIST
  symlinkSync(target, worktrees)
}
```

## Findings

### 1. Where Yarn 1 reads ancestor directories

Every yarn command goes through `start()` → `main()` → `config.init()`. Five things walk up from the cwd.

| # | Lookup | Code | What reaches an existing-but-unreadable file | What skips it |
|---|---|---|---|---|
| a | **rc walk before anything runs.** `start()` calls `getRcConfigForCwd(process.cwd(), argv)` to find `yarn-path` | [cli/index.js#L631-L633](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/index.js#L631-L633) → [rc.js#L22-L43](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/rc.js#L22-L43) → [util/rc.js#L41-L53](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/util/rc.js#L41-L53) (adds `<dir>/.yarnrc` and `.yarnrc.yml` for every ancestor) | `readFileSync` throws `EPERM` on `~/.yarnrc`. `parseRcPaths` swallows only `ENOENT` and `EISDIR` and rethrows everything else ([util/rc.js#L68-L76](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/util/rc.js#L68-L76)). This is failure 1. | `--no-default-rc` only. The check is a literal `args.indexOf('--no-default-rc')` on argv ([rc.js#L25](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/rc.js#L25)), so no env var or rc key turns it on. `YARN_IGNORE_PATH` doesn't help, because it's checked *after* the walk ([cli/index.js#L635](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/index.js#L635)). |
| b | **rc walk again for CLI args**, `getRcArgs(commandName, args)` | [cli/index.js#L263](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/index.js#L263) → [rc.js#L123-L128](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/rc.js#L123-L128). It starts from `--cwd` if given, else `process.cwd()`. | Same as (a). | Same as (a). `--cwd` only moves the start point, and the walk still goes to `/`. |
| c | **Registry config files**: `.yarnrc` and `.npmrc` in cwd, home, global prefix and *every ancestor* | [npm-registry.js#L257-L297](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/registries/npm-registry.js#L257-L297) (ancestor loop [L278-L283](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/registries/npm-registry.js#L278-L283)); the yarn registry reuses it for `yarnrc` ([yarn-registry.js#L86](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/registries/yarn-registry.js#L86)) | `fs.exists(loc)` is true (seatbelt allows metadata), then `fs.readFile(loc)` throws `EPERM` ([L290-L293](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/registries/npm-registry.js#L290-L293)). | `--no-default-rc` (`if (this.enableDefaultRc)`, [L264](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/registries/npm-registry.js#L264)). `--use-yarnrc <path>` only *adds* files ([L260-L262](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/registries/npm-registry.js#L260-L262); [rc.js#L34-L40](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/rc.js#L34-L40)). |
| d | **Workspace root search**, `findWorkspaceRoot(this.cwd)` in `config.init` | [config.js#L255](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/config.js#L255), [config.js#L773-L796](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/config.js#L773-L796). It reads each ancestor's manifest through `tryManifest`: `fs.exists` then `readJson` ([config.js#L748-L759](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/config.js#L748-L759)). | `readJson` throws `EPERM` on `~/Coding/croissant/package.json`, and nothing catches it. This is failure 2. | **No flag skips it.** The walk stops early only at the first manifest with a `workspaces` field ([L781-L788](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/config.js#L781-L788)). `--ignore-workspace-root-check` (`-W`) only affects `yarn add` ([add.js#L177](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/commands/add.js#L177), [L297](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/commands/add.js#L297)). |
| e | **Manifest normalisation of each manifest found in (d)** | `normalizeManifest` → `fix()` runs `fs.readdir(moduleLoc)` on the manifest's directory to look for README, AUTHORS, LICENSE and so on ([normalize-manifest/index.js#L32](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/util/normalize-manifest/index.js#L32), [fix.js#L35](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/util/normalize-manifest/fix.js#L35)) | A read-only mount of just `croissant/package.json` gets past (d), and then `scandir '/Users/torben/Coding/croissant'` fails. This is failure 3. | Nothing, short of making the directory itself readable. |

Lookups that are harmless here:
- `findPackageManager` reads ancestor `package.json` files inside an empty `try/catch` ([cli/index.js#L39-L58](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/index.js#L39-L58), called at [L293](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/index.js#L293)), so `EPERM` is swallowed.
- `findProjectRoot` only calls `existsSync` ([cli/index.js#L62-L76](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/index.js#L62-L76)), so metadata is enough.
- The lockfile, `.yarn-integrity` and `.pnp.js` all live in `lockfileFolder`, which is the workspace root or the cwd ([config.js#L256](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/config.js#L256); [cli/index.js#L568](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/index.js#L568); [run.js#L39](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/cli/commands/run.js#L39)). That's inside the worktree.
- The home paths come from `process.env.HOME` ([util/rc.js#L9](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/util/rc.js#L9)), which is seatbelt's private home. So `~/.yarnrc` is reached *only* through the ancestor walk, not as "the home rc".

The classic docs describe the rc behaviour as "Yarn will merge `.yarnrc` files up the file tree" ([classic.yarnpkg.com/en/docs/yarnrc](https://classic.yarnpkg.com/en/docs/yarnrc), source [website/lang/en/docs/yarnrc.md#L9](https://github.com/yarnpkg/website/blob/master/lang/en/docs/yarnrc.md)).

**Does EPERM vs ENOENT matter?** Yes:
- A path that doesn't exist on the host gives `ENOENT` and is skipped: (a) and (b) catch it, and (c) and (d) check `fs.exists` first.
- A path that exists but can't be read gives `EPERM`, and every lookup above lets it escape.
- So the only problem paths are ancestors that really hold one of these files. In croissant that means `~/.yarnrc` and `~/Coding/croissant/package.json`. No other ancestor has a `.yarnrc`, `.yarnrc.yml`, `.npmrc` or `package.json` (checked on the host).

**Can a combination keep yarn 1 inside the cwd?** Not with flags alone:
- `--no-default-rc` removes (a) to (c), but nothing removes (d) and (e).
- Stopping (d) early needs `"workspaces": []` in the project's own `package.json`. The project must also be `private`, as yarn requires for workspaces ([config.js#L873-L874](https://github.com/yarnpkg/yarn/blob/v1.22.22/src/config.js#L873-L874)). croissant already is.
- Applying `--no-default-rc` to *every* invocation is hard:
  - No env var exists for it.
  - A project `.yarnrc` can't switch it off, because the rc files are what's being skipped.
  - A `yarn` wrapper earlier on `PATH` can't be injected through `seatbelt({ env })`, because Sandcastle overwrites `PATH` after merging `env` ([seatbeltSandbox.ts#L142-L150](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltSandbox.ts#L142-L150)).
- The in-place alternative (option B below) avoids the flag by exposing `~/.yarnrc` read-only instead.

### 2. Sandcastle v0.14.1

**Worktree location is hard-coded.**
- `WorktreeManager.create` uses `join(repoDir, ".sandcastle", "worktrees")` and `join(worktreesDir, branch.replaceAll("/", "-"))` ([WorktreeManager.ts#L435](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/WorktreeManager.ts#L435), [L446](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/WorktreeManager.ts#L446)). `pruneStale` uses the same path ([L601](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/WorktreeManager.ts#L601)).
- No option or env var changes it. `createSandbox`'s `cwd` option moves the *repo* anchor, not the worktrees dir ([createSandbox.ts#L76-L83](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/createSandbox.ts#L76-L83)).
- `seatbelt()` is built on `createBindMountSandboxProvider` and receives the worktree path from Sandcastle, so a custom provider can't move it either.
- Open issue [#530](https://github.com/mattpocock/sandcastle/issues/530), "Allow configuring the worktrees base directory", proposes a `worktreesDir` option. It documents **symlinking `.sandcastle/worktrees`** as the current workaround, which "works post-#470".
- [#470](https://github.com/mattpocock/sandcastle/issues/470) (closed) made `pruneStale` realpath the dir ([WorktreeManager.ts#L606-L614](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/WorktreeManager.ts#L606-L614)).
- #530 also names the foot-gun: `pruneStale` deletes every directory under the target that isn't a registered worktree ([L618-L628](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/WorktreeManager.ts#L618-L628)). Point the symlink at a dedicated directory.

**What the seatbelt profile allows for the worktree's ancestors** ([seatbeltProfile.ts](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltProfile.ts)):
- `(deny default)`, then `(allow file-read-metadata)` for every path and `(allow file-read* (literal "/"))` ([L166-L167](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltProfile.ts#L166-L167)). So any ancestor can be `stat`ed and `existsSync`ed, but its files can't be opened and the directory can't be listed (`readdir` needs `file-read-data`). Only `/` itself is listable.
- File contents are readable only under `SYSTEM_READ_ROOTS` (`/bin`, `/usr`, `/System`, `/Library`, `/opt`, `/private/etc`, ...; [L50](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltProfile.ts#L50)), the host `PATH` toolchain dirs and read-only mounts. All of these are emitted as `(subpath …)` ([L223](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltProfile.ts#L223), [L263](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltProfile.ts#L263)).
- The worktree, git dirs, private home and private temp dir are read-write `(subpath …)` ([L265](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltProfile.ts#L265); assembled in [seatbeltSandbox.ts#L115-L152](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltSandbox.ts#L115-L152)). The private dirs are created with `makeTempDirectory({ prefix: "sandcastle-seatbelt-" })` in the host temp dir ([L65](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltSandbox.ts#L65)).
- Every mount is realpath'd before it enters the profile ([realMount, L98](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/seatbeltSandbox.ts#L98)). That's why a symlinked worktree is allowed at its real path.
- The docs say the same thing: "Paths outside the sandbox are visible as metadata: the agent can check that a path exists and read its size and timestamps, but not its contents" ([sandbox-providers.md#L192](https://github.com/mattpocock/sandcastle/blob/v0.14.1/docs/guide/sandbox-providers.md#L192)). They also say "Your home directory ... and other repos are hidden" ([L52](https://github.com/mattpocock/sandcastle/blob/v0.14.1/docs/guide/sandbox-providers.md#L52)).

**Can `mounts` expose a directory listing but not its contents?** No.
- A mount is `{ hostPath, sandboxPath (= hostPath), readonly }` ([sandbox-providers.md#L61-L78](https://github.com/mattpocock/sandcastle/blob/v0.14.1/docs/guide/sandbox-providers.md#L61-L78)), and it becomes `(subpath hostPath)` with `file-read*`.
- Mounting `~/Coding/croissant` read-only, so that yarn's `readdir` works, would expose the whole main checkout. That includes `croissant/.env` and `croissant/.sandcastle/.env`, which holds the agent token.
- Mounting a single file works (`subpath` of a file is that file), which is how option B exposes `~/.yarnrc`.

**Existing issues about yarn or package managers.** None in the tracker mention ancestor walks under seatbelt. The searches covered "yarn", "seatbelt EPERM", "package.json parent", "ancestor" and "corepack". Related issues:
- [#872](https://github.com/mattpocock/sandcastle/issues/872) (open): init hard-codes `npm install` in hooks.
- [#1616](https://github.com/mattpocock/sandcastle/issues/1616) (closed): the scaffolded Dockerfile has no corepack, so yarn and pnpm hooks fail.

### 3. Other tools walk up too: vitest

With yarn fixed in place (option B), `yarn -s test --run` printed `Test Files 32 passed (32)` and `Tests 233 passed (233)` but **exited 1**. Running vitest directly (`node_modules/.bin/vitest --no-coverage --run`) also exits 1, with the original `package.json` too. The cause is vitest's bundled ESM resolver (`getPackageScopeConfig` → `read`, in `node_modules/vitest/dist/chunks/index.BCY_7LL2.js`) reading the main checkout's `package.json` while it resolves `jsdom`:

```
Error: EPERM: operation not permitted, open '/Users/torben/Coding/croissant/package.json'
    at Object.readFileSync (node:fs:624:20)
    at read (file:///…/agent-probe/node_modules/vitest/dist/chunks/index.BCY_7LL2.js:564:17)
    at getPackageScopeConfig (…/index.BCY_7LL2.js:655:27)
    at packageResolve (…/index.BCY_7LL2.js:1805:25)
    …
 MISSING DEPENDENCY  Cannot find dependency 'jsdom'
```

So any yarn-only fix still leaves `yarn test` red when the worktree is inside the repo. Only a worktree with no such ancestors fixes both. Which upstream package this resolver comes from wasn't traced; only the stack above was observed.

### 4. Alternatives

- **Yarn berry via corepack.** Berry's `findProjectCwd` only calls `existsSync` and stops at the first `yarn.lock` ([berry Configuration.ts#L1481-L1500](https://github.com/yarnpkg/berry/blob/428a3eaf94d796b7f1491a611160b960cd7e48fc/packages/yarnpkg-core/sources/Configuration.ts#L1481-L1500)). `findRcFiles` reads only an ancestor `.yarnrc.yml` that exists ([L1424-L1462](https://github.com/yarnpkg/berry/blob/428a3eaf94d796b7f1491a611160b960cd7e48fc/packages/yarnpkg-core/sources/Configuration.ts#L1424-L1462)), and croissant has none. So berry's own walk would likely pass, but:
  - croissant has a v1 lockfile. Berry would have to rewrite it (not frozen), and it would bring in a different linker and config. That's a project migration, not a sandbox fix.
  - It doesn't fix vitest. Not tested.
- **npm with the yarn lockfile.** `npm ci` "**must** have an existing `package-lock.json`" ([npm-ci.md#L17](https://github.com/npm/cli/blob/latest/docs/lib/content/commands/npm-ci.md)). `npm install` only uses `yarn.lock` as a source of metadata ([npm-install.md#L14-L17](https://github.com/npm/cli/blob/latest/docs/lib/content/commands/npm-install.md)), so there's no frozen install. Not viable, and it doesn't fix vitest either.
- **`docker()`.**
  - Sandcastle's Claude Code Dockerfile template is `FROM node:22-bookworm` plus git, curl, jq and Claude Code ([InitService.ts#L240-L273](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/InitService.ts#L240-L273)). It deliberately ships no corepack ([L977-L1000](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/InitService.ts#L977-L1000)).
  - `node:22` bundles yarn 1.22.22 ([docker-node 22/bookworm/Dockerfile#L47](https://github.com/nodejs/docker-node/blob/main/22/bookworm/Dockerfile)). But "Yarn v1 is not bundled into `node` images as of Node.js 26.0.0" ([docker-node README, "Yarn v1 Classic bundling"](https://github.com/nodejs/docker-node#yarn-v1-classic-bundling)). croissant needs `"engines": { "node": "^26" }`, so a Node 26 image would need `RUN npm install --global yarn@1`.
  - The container's paths have no host ancestors, so this works in principle. It needs the Docker daemon, which isn't running here. Not tested.
- **`bwrap()`** is Linux and WSL2 only ([sandbox-providers.md#L95-L104](https://github.com/mattpocock/sandcastle/blob/v0.14.1/docs/guide/sandbox-providers.md#L95-L104)).

## Verified probe results

The probe is `~/Coding/croissant/.sandcastle/logs/probe.ts` (git-ignored). It calls `createSandbox({ branch, cwd: PROBE_REPO, sandbox: seatbelt({ mounts }) })` and runs each command through `sb.exec` with `set -o pipefail`, so the exit code shown is yarn's own. Raw outputs are in `.sandcastle/logs/probe-tmpdir.out` and `probe-inplace.out`.

**Baseline** (croissant as-is, `cd ~/Coding/croissant && npx tsx .sandcastle/logs/probe.ts`):

```
$ yarn --version
Error: EPERM: operation not permitted, open '/Users/torben/.yarnrc'
    at parseRcPaths (/opt/homebrew/Cellar/yarn/1.22.22/libexec/lib/cli.js:97913:78)
    at Object.findRc (…/cli.js:97927:10)
    at getRcConfigForCwd (…/cli.js:57500:74)
exit=1
$ yarn --no-default-rc install --frozen-lockfile
error Error: EPERM: operation not permitted, open '/Users/torben/Coding/croissant/package.json'
exit=1
$ test -e …/croissant/package.json && echo exists-ok; cat …/croissant/package.json; ls …/croissant
exists-ok
cat: /Users/torben/Coding/croissant/package.json: Operation not permitted
ls: /Users/torben/Coding/croissant: Operation not permitted
```

**Recommended fix (option A), verified.** Setup:

```
git clone --no-local ~/Coding/croissant ~/Coding/croissant/.sandcastle/logs/clone
mkdir -p "$(realpath $TMPDIR)/sandcastle-probe-worktrees"
ln -s "$(realpath $TMPDIR)/sandcastle-probe-worktrees" ~/Coding/croissant/.sandcastle/logs/clone/.sandcastle/worktrees
cd ~/Coding/croissant && PROBE_REPO=$PWD/.sandcastle/logs/clone npx tsx .sandcastle/logs/probe.ts
```

The clone stands in for croissant: its ancestors include both `~/Coding/croissant/package.json` and `~/.yarnrc`. Result:

```
worktree: /Users/torben/Coding/croissant/.sandcastle/logs/clone/.sandcastle/worktrees/agent-probe
$ node -p "process.cwd()"
/private/var/folders/d0/…/T/sandcastle-probe-worktrees/agent-probe
exit=0
$ yarn --version
1.22.22
exit=0
$ yarn install --frozen-lockfile 2>&1 | tail -4
[5/5] Building fresh packages...
$ husky
error: could not write config file /Users/torben/Coding/croissant/.sandcastle/logs/clone/.git/config: Operation not permitted
Done in 52.44s.
exit=0
$ yarn -s lint 2>&1 | tail -2
Found 0 warnings and 0 errors.
Finished in 236ms on 118 files with 101 rules using 8 threads.
exit=0
$ yarn -s typecheck 2>&1 | tail -3
exit=0
$ yarn -s test --run 2>&1 | … | grep -E "^ *(Test Files|Tests) "
 Test Files  32 passed (32)
      Tests  233 passed (233)
exit=0
```

Also checked in the same layout:
- `ls <symlinked worktree path>/package.json` resolves inside the sandbox.
- A `git commit` inside the sandbox works, and the commit shows on the clone's `agent/probe` branch on the host.
- The husky `prepare` error is harmless: Sandcastle mounts `.git/config` read-only, and the install still exits 0.

**In-place fix (option B), partly works.** The worktree stays inside the repo, with:
- `seatbelt({ mounts: [{ hostPath: '~/.yarnrc', sandboxPath: '~/.yarnrc', readonly: true }] })` (absolute path in the probe);
- `"workspaces": []` added to the worktree's `package.json` (written inside the sandbox, then reverted).

Result:
- `yarn --version`, `yarn install --frozen-lockfile`, `yarn -s lint` and `yarn -s typecheck` all exit 0.
- `yarn -s test --run` passes all 233 tests but **exits 1**, because of the vitest `EPERM` in finding 3.
- `yarn add -D left-pad` fails with "Running this command will add the dependency to the workspace root ... -W flag".

Cleanup: the `agent/probe` branches and worktrees were removed (`git worktree remove --force`, `git worktree prune`, `git branch -D agent/probe`), and so were the clone and the `$TMPDIR` target. `git status` in croissant is clean.

## Options compared

| Option | Covers agent-typed yarn | Fixes vitest | Changes the project | Exposes host data | Verified |
|---|---|---|---|---|---|
| **A. Symlink `.sandcastle/worktrees` to a dedicated `$TMPDIR` dir** (set up in `main.ts`) | yes | yes | no (`.sandcastle/worktrees/` is git-ignored) | no | yes, `createSandbox` + `exec` |
| B. Read-only mount of `~/.yarnrc` + `"workspaces": []` | yes | **no** | yes (`package.json`; `yarn add` needs `-W`) | `~/.yarnrc` (only `lastUpdateCheck` today) | yes, test exits 1 |
| B'. `--no-default-rc` instead of the mount | only commands we write; not the agent's own | no | yes | no | install only |
| Mount the main checkout dir read-only | yes | yes | no | **whole main checkout, incl. `.env` files** | not tried, rejected |
| Yarn berry via corepack | yes | no | yes (lockfile migration) | no | no |
| npm with `yarn.lock` | n/a | no | yes | no | no (`npm ci` needs `package-lock.json`) |
| `docker()` with a Node 26 image + `npm i -g yarn@1` | yes | yes | Dockerfile only | no | no (daemon not running) |

## Open questions

- **Session capture with a symlinked worktree.** Sandcastle builds the Claude session path from `ctx.sandboxRepoDir`, the symlink path ([Orchestrator.ts#L600-L606](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/Orchestrator.ts#L600-L606), [SessionStore.ts#L611-L634](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/SessionStore.ts#L611-L634)). Processes in the sandbox see the real path (`$PWD` and `process.cwd()` were both `/private/var/folders/…`). If Claude Code files the session under the real path, `copyFileOut` won't find it and the iteration fails with `SessionCaptureError`. Not verified: a real `claude -p` couldn't run in the probe. If it fails, `claudeCode(MODEL, { captureSessions: false })` should avoid the failure ([AgentProvider.ts#L1712-L1717](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/AgentProvider.ts#L1712-L1717), [L1811](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/AgentProvider.ts#L1811)), at the cost of usage stats and resume. A real `npx tsx .sandcastle/main.ts <issue>` run will settle it.
- **Claude Code and `/tmp/claude-501`.** Inside the sandbox, `claude -p` (no login in the probe) ended with `EPERM: operation not permitted, open '/tmp/claude-501'`. This looks like the same class of problem, a host path that exists but can't be read, here created by a Claude Code session running on the host. It would hit any worktree location. It's out of scope for yarn, but it needs checking in the first real `run()`.
- **`$TMPDIR` lifetime.** Whether macOS periodically purges `/var/folders/…/T` was not checked against a primary source. Sandcastle removes clean worktrees on close and keeps the branch, so purging only matters for a worktree preserved because it had uncommitted changes ([createSandbox.ts#L222-L223](https://github.com/mattpocock/sandcastle/blob/v0.14.1/src/createSandbox.ts#L222-L223)). Any other dedicated directory outside `$HOME` works, as long as no ancestor holds a `package.json`, `.yarnrc`, `.yarnrc.yml` or `.npmrc`. Avoid world-writable parents like `/Users/Shared` for a symlink target.
- **Upstream.** Sandcastle #530's `worktreesDir` option would replace the symlink. It may be worth commenting there with the seatbelt/yarn motivation.
- **Yarn cache.** `HOME` is private and fresh for each sandbox, so every `yarn install` downloads everything (about 53 s here). A read-write mount of a shared cache dir with `--cache-folder` could speed this up. Not tested.

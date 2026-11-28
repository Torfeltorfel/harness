# Lint rules

Rules worth turning on beyond a linter's defaults, grouped by the failure they prevent. Judged together with the tools in [`guardrails.md`](guardrails.md). Rule names are for Oxlint; check them against `oxlint --rules` for the installed version.

## React: re-renders and render loops

Agents often write unstable effect dependencies, state updates during render, and components defined inside components. These rules catch that before anything runs. They need the `react` plugin enabled.

On with Oxlint's `correctness` category:

- `react/exhaustive-deps`: effect and memo dependencies must match what the callback uses. Make it an error. The common agent "fix" is an unstable dependency or a blanket `useCallback`, so review fixes, and block inline disables (see below).
- `react/set-state-in-render`: state set during render, a direct render loop.
- `react/set-state-in-effect`: state set synchronously in an effect, usually derived state that belongs in render.
- `react/static-components`: a component defined inside another, remounted on every render and losing its state.
- `react/purity`: impure calls during render (`Date.now()`, `Math.random()`), which give different output on each render.
- `react/refs`: refs read or written during render.

Turn on explicitly:

- `react/rules-of-hooks` (pedantic): hooks only at the top level of components and hooks. Make it an error.
- `react/no-array-index-key` (perf): index keys break state when a list is reordered or filtered. A warning; it is noisy on static lists.
- `react/jsx-no-constructed-context-values` (perf): a new context value object on every render re-renders every consumer. Only without the React Compiler, which memoizes this.

With the React Compiler, the `correctness` rules above matter more: code that breaks them is skipped by the compiler.

## Disable comments

Agents silence a rule instead of fixing the code. Run Oxlint with `--report-unused-disable-directives`. Oxlint cannot forbid disables for specific rules; flag new disable comments in the diff instead.

## Tests: disabled, focused and empty tests

Agents get a red suite green by skipping a test, focusing another, or dropping its assertions. These rules parse the code, so they back up the line-counting `protect-tests` hook and its CI check. They flag every skip in a file, not only new ones, and can't see a removed assertion. They need the `jest` or `vitest` plugin enabled.

- `jest/no-disabled-tests`: `.skip`, `xit` and `xdescribe`.
- `jest/no-focused-tests`: `.only`, `fit` and `fdescribe`, which silently skip every other test.
- `jest/no-commented-out-tests`: a test commented out instead of deleted.
- `jest/expect-expect`: a test with no assertion. Set `assertFunctionNames` if the project asserts through helpers.
- `jest/no-restricted-matchers`: ban loose matchers such as `toBeTruthy`, `toBeDefined` and `toBeFalsy` where an exact value is known.

# React renders

**Proves:** how often a component tree renders for a fixed interaction, before and after the change.

**Produce:**
- Write a test that wraps the component under test in React's `<Profiler>` and counts `onRender` calls while a fixed interaction script runs (Testing Library):

  ```tsx
  const renders: string[] = [];
  render(
    <Profiler id="tree" onRender={(_, phase) => renders.push(phase)}>
      <ComponentUnderTest />
    </Profiler>,
  );
  await user.type(screen.getByRole('textbox'), 'abc');
  console.log(`renders: ${renders.length}`, renders);
  ```

- Run it on head, then on the fixed point in a temporary worktree (`git worktree add`), with the same test file. Write both outputs to `react-renders.txt`.
- When the project wants to keep the count, turn the log into an assertion (`expect(renders).toHaveLength(n)`) and commit it as a render guard. Otherwise the test is evidence only: delete it after the run.

**Pin:** StrictMode on or off (it double-renders in development), React version, React Compiler on or off, the interaction script.

**Limit:** the count covers commits of the wrapped tree, not why each render happened. Profiler timings (`actualDuration`, `baseDuration`) vary run to run: report counts, never timings. For the cause of a render, React DevTools Profiler ("why did this render?") is the manual aid.

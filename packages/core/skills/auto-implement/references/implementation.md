# Auto Implement - Implementation steps (Phase 2)

How to write tests and implement in Phase 2. The main session does this. The order is Spec → tests → implementation (`rules/stdd-spec-first.md`).

## 1. Before you start

- **Read the Spec**: REQUIREMENTS.md, the technical design and the test design of the target feature (TECH_DESIGN.md and TEST_PLAN.md when `docs.lineup` is `single`; API_DESIGN.md, SCREEN_DESIGN.md, each test design and TEST_DESIGN.md when it is `layered`), and the PLAN if there is one.
- **Read the conventions**: `AGENTS.md` / `CLAUDE.md` / `.claude/docs/coding-conventions.md` (if they exist), and the layer conventions in the common ARCHITECTURE.md.
- **Look for what already exists**: before writing your own, look for an equivalent in this order.
  1. Inside the project (under each `apps[].path` and the shared directories)
  2. Packages and libraries it depends on
  3. Standard features of the framework or platform
- For stack-specific implementation knowledge (UI, database changes, E2E, etc.), use the skills of the plugins listed in `plugins` in `.stdd.config.yml`.

## 2. Decide the shape of the data first

Before writing tests, decide the shape of the internal data (state machines, tables, types), so that the processing can be written from that shape.
If the shape you decided differs from TECH_DESIGN.md in a way visible from outside (APIs, screen items, tables), go back to the Spec instead of starting implementation.

## 3. Tests (Red)

1. Write tests following the test plan (TEST_PLAN.md, or the rows of the per-layer test designs with `layered`), in the order Unit → Integration → E2E. Put the target requirement ID on each test.
2. Run only the tests you wrote and confirm that they fail.
3. Commit the tests. Except in `quick`, go to Phase 2.5 (test review) here.

## 4. Implementation (Green)

1. Make the smallest diff that passes the tests. Do not add abstractions that are not in the Spec or provisions for the future (unused arguments, settings, extension points).
2. Run only the target tests and confirm that they pass.
3. Run `commands.typecheck` in each app. Fix build and type errors one at a time, rerunning after each fix.
4. Commit the implementation.

## 5. How to run tests

In `apps[].path` of the target app, run `commands.test` with the tests you created or changed as arguments.

```bash
# Example (use the actual values in .stdd.config.yml)
cd <apps[].path> && <commands.test> <target test file>
```

Full runs belong to QA (`qa-engineer`), pre-push and CI. The hook `test-scope-guard.sh` warns about runs that are not narrowed down.
When a full run is needed, for example after changing a shared component, prefix the command with the reason: `STDD_FULL_TEST_REASON="<reason>" <commands.test>`.

If the test output is long, you may have a subagent on a lighter model summarize the result. Check the original output when judging the cause of a failure.

## 6. How much to verify, and in what scope

Follow `rules/stdd-spec-first.md` "How much to verify". In Phase 2, finish as follows.

- Once the target tests and `commands.typecheck` pass, the implementation is done. Do not rerun in the same state or verify again
  in another way, because that duplicates the pre-PR review.
- When a non-functional requirement has a numeric threshold, measure first, identify the largest cause, and keep only changes that clearly improve it and pass the tests.
- Do not implement improvements you find outside the scope of the PLAN; write them in the notes of the PLAN or in the completion report.

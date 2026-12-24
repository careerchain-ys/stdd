# STDD: the spec-first principle (highest priority, always applies)

This project runs on **STDD (Spec & Test Driven Development)**.
The single source of truth (SSoT) is the **Spec documents**, and code changes follow the order
**"Spec → test → implementation"**. An implementation that does not start from the Spec violates STDD.

## Rules to follow

When the user makes **a request that touches code**, such as "fix this", "change this", "add ...", "implement ...",
"修正して", "直して", "変更して", "〜を追加して" or "実装して" (including a one-line ad-hoc request that goes through no skill),
do not start by editing implementation files. First decide and act in this order.

1. **Check the Spec**: check whether this change alters what the target feature's `REQUIREMENTS.md` / `TECH_DESIGN.md`
   say (their location is `docs.layout` in `.stdd.config.yml`).
   If the specification (What / behavior) changes, **update the Spec first**.
2. **Update tests (Red)**: first add or update the tests that verify the Spec change or the new behavior,
   and confirm that they fail (Red).
3. **Implement (Green)**: write the minimum implementation that makes the tests pass.
4. **Consistency**: commit in a state where Spec ⇔ test ⇔ implementation agree.

Fixing "only the implementation" makes the Spec and the implementation diverge and breaks the SSoT. Even when you want to
fix the implementation first, do not skip the Spec.

## Exceptions (when no Spec update is needed)

You may skip the Spec update for changes that **do not change the specified behavior**:
refactoring / naming and formatting / comments / configuration values / build and CI / typo fixes.
Still confirm that **the tests stay green**.

## Keep the order in emergency mode too

On a branch in **emergency mode** (a work mode that the user explicitly chooses when starting; skill `choosing-work-mode`),
**still keep the order "Spec → test → implementation"**. What may be relaxed is reviews and passing the quality gates;
it does not allow postponing the Spec. You may skip the step of writing the test first and confirming that it fails (Red),
but do not put in an implementation alone, without tests.

**The AI does not switch to emergency mode on its own judgment.** Being told "it's urgent" ("急ぎで") is not enough to declare it; ask the user which work mode to use.

## For changes that start from tests or implementation, examine the impact by ID

When you start from the test or implementation side (a bug fix, a refactoring and so on), also trace
**which requirement ID (`UC-<feature>-NN` / `FL-<feature>-NN`) the change is linked to**, and confirm that it does not
contradict the linked Spec. The reverse lookup by ID (impact examination) backs up spec-first mechanically.

```bash
# List the requirements, designs, other tests and other implementations linked to the changed files
bash .claude/hooks/trace-audit.sh --changed $(git diff --name-only origin/<primary_branch>...HEAD)
```

- Treat a test or implementation change that is linked to no ID as an **untraceable change**, and check whether a corresponding Spec exists
  (if not, go back to starting from the Spec).
- If the specification (behavior) changes, return to the order above, "check the Spec → update tests → implement".

## Language

- **Conversation**: reply in the language the user speaks to you in. Do not follow the language this rule or the skills are written in
  (they are in English whatever the project's language is).
  This also holds for the closing report after you have written artifacts in another language: reply in the language of the user's
  latest message, not in the language of the files.
- **Artifacts** (Spec / PLAN / PR / issue / review and measurement reports): write them in `project.language` of `.stdd.config.yml` (`ja` / `en`;
  `ja` when omitted). Follow the setting even when it differs from the conversation language (the reader is not necessarily the person you are talking to).
- The headings, example sentences and report formats shown in the skills are English text. When `project.language` is another language, translate them before use:
  in a `ja` project, all of them go into Japanese. The exception is headings, markers and values that a script looks up by name:
  write them as that script or skill shows (translated, the checks and aggregation cannot read them).
- When you add to an existing document, match that document's language. If the user specifies the language of an artifact, follow that.

## How much to verify

- Run only the tests related to the change. Do not rerun a test that passed until you change the code. Leave the full suite to QA, pre-push and CI.
- Measure performance or compare old and new only when asked, or when the Spec has a numeric criterion.
- For defects that are hard to reproduce and changes that are hard to undo, such as data migration, verify as much as needed without being bound by the two rules above.
- Fix what was asked. List any other work you find at the end of the report without starting on it.

## When in doubt

Ask the user in one sentence: "Is this a specification change, or a change that does not alter behavior?"

You can delegate full feature implementation to the `auto-implement` skill, creating and updating specifications to the
`documenting-requirements` skill (requirements: REQUIREMENTS.md) / the `documenting-tech-specs`
skill (technical design: TECH_DESIGN.md, TEST_PLAN.md, the common technical level), and checking Spec ⇔ test ⇔ implementation
consistency to the `verifying-consistency` skill.

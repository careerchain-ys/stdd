---
name: reverse-engineering-feature-spec
description: |-
  Guidelines for reverse-engineering the implementation of an existing feature/page into feature-level spec documents (REQUIREMENTS.md + TECH_DESIGN.md + TEST_PLAN.md) and tests (E2E / Unit / Integration). Use it to accurately document and test a feature that already works, not to specify a new feature. To reverse-engineer the whole project (common level), use reverse-engineering-common-spec.
when_to_use: |-
  When working on "reverse engineering", "spec from existing code", "document an existing feature", "document a feature", "write tests from the implementation", "improve spec coverage", 「リバースエンジニアリング」「既存コードからspec」「既存機能のドキュメント化」「機能のドキュメント化」「実装からテスト作成」「specカバー率向上」.
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# Reverse engineering a feature spec

Closely read the implementation code of a **single feature / page** that already works, and create feature-level spec documents (REQUIREMENTS.md + TECH_DESIGN.md + TEST_PLAN.md) and tests (E2E / Unit / Integration) that accurately reflect its behavior.

> **Prerequisite (recommended)**: if the project-wide **common level** (`docs/common/REQUIREMENTS.md` + `ARCHITECTURE.md` + `TABLE_DEFINITION.md` + `API_SPEC.md`) does not exist yet, create it first with the `reverse-engineering-common-spec` skill; you can then build on the layer conventions, shared domain model, table definitions and API contract, which improves accuracy. If it already exists, start with this skill. The common level is the SSoT for the data model and APIs, so the feature side refers to the common `TABLE_DEFINITION.md` / `API_SPEC.md`.

## Principles

### Wording in the spec accurately reflects the implementation

In reverse engineering, **the implementation is the truth (Source of Truth)**. The spec faithfully documents the behavior of the implementation; do not write it from ideals or guesses.

Do not write from common knowledge (e.g. phone numbers have 10-11 digits) or with similar wording (e.g. "Back" when it is actually "Previous"); check the implementation before writing.

**What to check** ("Where to check" is the **kind of source**. The parentheses give an example from a representative stack, so map it to the stack in use):

| Item | Where to check (kind of source) | Common mistakes |
|------|--------|--------------|
| Button labels | Text in the view/template (e.g. JSX) | Wrote "Submit" but it is actually "Save" |
| Validation rules | Validation definitions (e.g. Zod schema `schema.ts`) | Making up digit counts and formats |
| Error messages | Messages in the validation definitions (e.g. Zod message) | Guessing a generic message |
| Form field names | Label elements (e.g. `<label>` / `getByLabel` / `aria-label`) | Making up field names |
| Page navigation targets | Routing/redirects (e.g. `router.push()` / `redirect()`) | Making up paths |
| API calls | Handler/communication layer (e.g. Server Actions / fetch) | Making up endpoints |
| DB operations | Data access layer methods (e.g. repository layer) | Making up table and column names |
| Type definitions | Domain model types (e.g. under `domain/models`) | Making up field names |

For what to check in each category, common mistakes, and how to verify (e.g. matching wording with grep), see the [accuracy guide](guides/accuracy.md).

---

## Quick Start

### Prerequisites

- There is implementation code in which the target feature already works
- The corresponding spec documents (REQUIREMENTS.md / TECH_DESIGN.md / TEST_PLAN.md) do not exist or are insufficient

### Workflow

The phase numbers correspond to the Phase headings below.

1. Read the implementation code (closely)
2. Create REQUIREMENTS.md (describe the behavior from the user's viewpoint)
3. Capture the UI with Playwright MCP → create a Figma file
4. Create TECH_DESIGN.md (centered on logic design; refer to common for the data model / API) / 4.5 Create TEST_PLAN.md (test strategy)
5. Write tests (E2E, plus Unit / Integration as needed)
6. Check consistency with `/verifying-consistency` and fix mismatches by aligning the spec with the implementation

---

## Phase 1: Read the implementation code

Read closely in the order page/screen (entry point) → client/UI components → validation definitions → handler/business logic layer → domain layer → DB schema to understand the whole feature. Read UI text, concrete validation values, error messages, and table and column names **accurately**.

Follow the [code reading guide](guides/code-reading.md) as you go: it covers what to check in each layer (with example file locations in a representative stack) and what to note while reading (routing, screen transitions, form fields, button labels, conditional branches, error messages, DB, external integrations).

---

## Phase 2: Create REQUIREMENTS.md

Follow the template of the `documenting-requirements` skill.

### Rules specific to reverse engineering

**1. Extract use cases (behavior + acceptance criteria) from the behavior of the implementation**

From the conditional branches and state transitions in the code, identify the paths users take exhaustively. Put the main flow in the behavior (numbered steps, explicit subject), and exceptions, boundaries and branches in the acceptance criteria (EARS).

**Give each use case a traceability ID `UC-<feature>-NN`** (the `**ID**:` line right under the heading; carry it through TECH_DESIGN §1.1 / the target IDs in TEST_PLAN / the title tags `[UC-<feature>-NN]` of the tests you write). Add the same ID tags to the existing tests of the target, and check with `bash .claude/hooks/trace-audit.sh` that there are no gaps across requirements ⇄ design ⇄ tests ⇄ implementation.

```
# Conditional branch in the code → behavior / acceptance criterion of the use case
if (form.isValid) → behavior of the normal case (steps)
if (error.type === 'validation') → acceptance criterion (IF: on a validation error)
if (error.type === 'network') → acceptance criterion (IF: on a network error)
```

**2. Copy UI text accurately from the implementation**

Write button labels and the like exactly as implemented, without shortening (e.g. if the implementation says "Save and continue", do not write "Continue"). → [Accuracy guide §1](guides/accuracy.md)

**3. Criteria for Priority**

When reverse engineering, decide Priority by these criteria:

| Priority | Criteria |
|----------|---------|
| P0 | Main normal flows, core business features |
| P1 | Important error handling, validation |
| P2 | Edge cases, infrequent operations |

**4. Place a "To confirm" marker on items that cannot be read from the implementation**

Business goals and Priority cannot be settled from the implementation alone, so place a ["To confirm" marker](../documenting-requirements/SKILL.md) with a hypothesis there.
Do not write how the document came about (SSoT principle).

---

## Phase 3: Capture the UI → create a Figma file

After creating REQUIREMENTS.md, use Playwright MCP to take screenshots of the implemented UI and organize them as a Figma design file.

Follow the [Figma capture guide](guides/figma-capture.md): capture plan (list of screens and states to capture) → log in as a test user, operate and capture each screen → log out → organize as frames in Figma → add links with node-id to "2.4 UI/UX and screens" in REQUIREMENTS.md → delete the screenshots (do not commit them to git). The guide also has the screen states to identify (initial, with data, forms, modals, operation results, responsive) and the entry format.

---

## Phase 4: Create TECH_DESIGN.md

Follow the template of the `documenting-tech-specs` skill. With `docs.lineup: layered`, create API_DESIGN.md / SCREEN_DESIGN.md in Phase 4, and the per-layer test designs and TEST_DESIGN.md in Phase 4.5 (read TECH_DESIGN / TEST_PLAN below accordingly). The chapters are **1. Overview / 2. Key design decisions (optional) / 3. Screen items (required only for features with screens) / 4. Logic design (core) / 5. Error handling / 6. Non-functional requirements (optional)**.

> The core of TECH_DESIGN is the logic design. The common level is the SSoT for the data model / API (rule 4). The test strategy goes in a separate file, `TEST_PLAN.md` (Phase 4.5).

### Rules specific to reverse engineering

**1. Copy type definitions accurately from the implementation**

Write domain model types (e.g. Entity types under domain/models) and schema types as they are, with the file they were copied from. Do not write types from guesses (watch for split fields and overlooked nullables). → [Accuracy guide §6](guides/accuracy.md)

**2. Copy validation rules accurately from the validation definitions (e.g. Zod schema)**

Write the concrete digit counts, limits and format patterns, and the error message wording, as they are. → [Accuracy guide §2](guides/accuracy.md)

**3. The logic design accurately reflects the flow of the implementation**

Write out the flow input → validation → business logic → persistence → output accurately from the handler/business logic layer of the implementation (e.g. Server Actions / service layer).

**4. Refer to common for the data model / API**

Do not write table definitions, ER diagrams or API design in TECH_DESIGN (they would be maintained twice, here and in common). Refer to the common `TABLE_DEFINITION.md` / `API_SPEC.md`, and keep them matching the generated DB type definitions (e.g. `supabase/generated/database.types.ts` for Supabase).

---

## Phase 4.5: Create TEST_PLAN.md

Write the test strategy in the per-feature `TEST_PLAN.md` (not in TECH_DESIGN). Follow the template of the `documenting-tech-specs` skill.

---

## Phase 5: Write tests

### E2E tests

Follow the `e2e-testing` skill and write them based on the test strategy in TEST_PLAN.md.

**Points specific to reverse engineering**:

1. **Operate the actual screen and check how it works before writing the test**
   - Check which user the test data (seed data) belongs to and in what state
   - Check screen transitions and display through actual UI operations

2. **Take locators accurately from the implementation's view/template (e.g. JSX)** (e.g. if the button text in the implementation is "Save and continue", `getByRole('button', { name: 'Save and continue' })`)

3. **Check test data in the seed files**
   ```
   # Example: Supabase seeds
   supabase/seeds/*.sql
   ```

### Unit / Integration tests

Write them at the test levels set by the test strategy in TEST_PLAN.md.

---

## Phase 6: Consistency check

### Run `/verifying-consistency`

After all documents and tests are written, check consistency with the `/verifying-consistency` command.

### How to fix mismatches

In reverse engineering, the principle is to **align the spec with the implementation**.

```
❌ Change the implementation to match the spec (prohibited in principle in reverse engineering)
✅ Fix the spec to match the actual behavior of the implementation
```

**Exception**: if the implementation has an obvious bug, record it as a bug and fix it separately.

---

## Basic policy on spec granularity

| Principle | Rule | Example |
|------|--------|------|
| **A: 1 flow = 1 spec** | A series of operations from start to completion is 1 spec | Password reset, sign-up |
| **B: Group related screens** | List + detail of the same data, etc. is 1 spec | Notification list + detail |
| **C: Split when complex** | Split at 7 or more use cases or over 1000 lines of implementation | Dashboard (by tab) |
| **D: An added feature may have its own spec** | A feature added to an existing screen may be placed as an independent spec | Adding a rating button |

**Confirm before starting**: based on the policy above, confirm the spec granularity (which screens and features go into 1 spec) and the scope (how far to cover) with the developer before starting work (changing granularity or scope later means redoing both the spec and the tests).

---

## Checklists

Each time you finish a phase (code reading, REQUIREMENTS.md, UI capture, TECH_DESIGN.md, TEST_PLAN.md, tests, final check), go through the matching section of the [checklists by phase](guides/checklists.md).

---

## When NOT to Use This Skill

Do not use this skill for:

- **Reverse engineering the whole project / common level** (creating `docs/common/` when introducing STDD): use the `reverse-engineering-common-spec` skill
- **Specifying a new feature**: use the `documenting-requirements` (requirements) / `documenting-tech-specs` (technical design) skills
- **Planning implementation tasks**: use the `documenting-plans` skill
- **Writing only E2E tests** (when the spec documents already exist): use the `e2e-testing` skill
- **Bug fixes**: fix directly instead of reverse engineering

---

## Reference files

In addition to those mentioned above (reverse engineering the common spec, the requirements and technical design skills, this skill's guides):

- **E2E test guide**: [e2e-testing skill](../../../plugins/playwright/skills/e2e-testing/SKILL.md) (`playwright` plugin)
- **PLAN documents**: [documenting-plans skill](../documenting-plans/SKILL.md)
- **Examples of STDD violations**: [stdd-violations guide](../documenting-requirements/guides/stdd-violations.md)
- **DB type definitions**: generated DB type definitions (e.g. `supabase/generated/database.types.ts` for Supabase)

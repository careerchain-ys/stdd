# STDD violations and countermeasures

This document records STDD violations that actually happened and shares the lessons, so that the same mistakes are not repeated.

## Required checklist before starting implementation

Write implementation code only after every item in this checklist is ✅ (if the implementation is written before the tests, the tests become a copy of the implementation and cannot detect gaps in the specification).

```
□ 1. Read the corresponding REQUIREMENTS.md
□ 2. Read the corresponding TECH_DESIGN.md
□ 3. Checked the test level (E2E / Integration / Unit) for each target ID in the test strategy of TEST_PLAN.md
□ 4. Created the test files (Red)
□ 5. Committed the test files
```

---

## Violation 1: Starting implementation without writing tests

**Date**: 2026-01-04
**Feature**: Password reset (`<app.id>`)

### ❌ What went wrong

```
1. Create REQUIREMENTS.md + TECH_DESIGN.md ✅
2. Break down into tasks ✅
3. Start implementing Server Actions ❌ ← The mistake is here! Tests were skipped
4. Implement the UI ❌
5. Create tests (afterwards) ❌ ← Tests were written after the implementation
```

### ✅ Correct procedure

```
1. Create REQUIREMENTS.md + TECH_DESIGN.md ✅
2. Break down into tasks ✅
3. Create Unit tests ✅ ← Written before the implementation
4. Create Integration tests ✅
5. Create E2E tests ✅
6. Commit the tests ✅
7. Implement + update tests (Red → Green) ✅
8. Run the tests and confirm they pass ✅
```

### Lessons

- Writing tests first prevents gaps in understanding the specification and lets you run the Red-Green-Refactor cycle
- When breaking work into tasks, place test creation before implementation

### Preventing recurrence

- Before starting an implementation task, go through the "Required checklist before starting implementation"

---

## Violation 2: Implementing without checking the test plan

❌ TEST_PLAN.md has target IDs for which Integration is to be done, but you write only Unit tests and start implementing.

✅ In the tables of TEST_PLAN.md, check the target IDs and test levels to be done, write and commit all of those tests, and then start implementing.
`bash .claude/hooks/trace-audit.sh` detects omissions as "missing test implementation".

---

## Violation 3: Creating E2E tests without looking at TEST_PLAN.md

### ❌ Bad example

```typescript
// TEST_PLAN.md says "no E2E test is needed for the terms of service", but one is created anyway
test('terms of service link opens in a new tab', async ({ page }) => {
  // This test is not in TEST_PLAN.md = not needed
});
```

### ✅ Correct procedure

```
1. Receive the task: "Create E2E tests for the login feature"
2. Check the documents:
   - Read docs/<app.id>/login/REQUIREMENTS.md
   - Read docs/<app.id>/login/TEST_PLAN.md
   - Check the "Test strategy by use case" section of TEST_PLAN.md
3. Implement:
   - Implement only the test cases marked to be done in TEST_PLAN.md
   - Do not create tests that are not in TEST_PLAN.md
```

---

## Rules for updating Spec documents when you change implementation or tests

**Principle**: When you change tests or implementation, **check whether the corresponding REQUIREMENTS.md and TECH_DESIGN.md also need updating, and update them as appropriate** (if only the Spec is left outdated, it can no longer be trusted as the SSoT).

**Keep the SSoT principle when updating too.** Write only the current, latest specification in the Spec, and no before/after comparisons, reasons for changes or "added this time". Leave history to git log, PRs and issues. For details, see [SKILL.md "SSoT principle"](../SKILL.md).

### Update rules when changing tests

1. **When you add or remove tests**
   - Bring the relevant rows of TEST_PLAN.md (target ID, test level, rationale) in line with the current tests. Do not write counts or lists of test cases
   - **Do not write reasons for removal or notes that something "was removed"** (git log keeps the history)
   - You may explain what covers it now in the rationale column, such as "this case is covered by a Unit test"

2. **When you change how a test is implemented**
   - If the test level does not change, do not change the Spec (the test file holds how the test is written)

### Update rules when changing implementation

1. **When you change the implementation approach**
   - Rewrite the relevant "Key design decisions" and "Logic design" sections of TECH_DESIGN.md to describe **only the current approach**
   - You may write "the reason this approach is used now" (design rationale). Do not write "the reason for changing from the previous approach" (history)

2. **When you change the UI**
   - Rewrite the use cases (behavior + acceptance criteria) and screen specifications in REQUIREMENTS.md so that they reflect **only the current UI**
   - Rewrite the "Screen items" section of TECH_DESIGN.md
   - **Check and update both the E2E tests and the Integration tests**

### Update checklist

```
□ 1. Checked and updated the target IDs, test levels and rationale in TEST_PLAN.md
□ 2. Updated the design decisions and logic design in TECH_DESIGN.md to "the current specification only"
□ 3. Checked with the Self-check in SKILL.md that no sentence describes the history of changes
□ 4. Checked the use cases (behavior + acceptance criteria) and screen specifications in REQUIREMENTS.md
□ 5. Checked that the E2E tests are consistent with the implementation, and updated them
□ 6. Checked that the Integration tests are consistent with the implementation, and updated them
```

When you change the UI, check **both** the E2E tests and the Integration tests (if you fix only one, the other keeps assuming the old UI).

---

## Examples

### Example 1: A test case was removed

✅ **Good example** (TEST_PLAN.md states only what covers it now):

```markdown
| UC-signup-04 | Email format validation | P1 | ❌ | ❌ | ✅ | HTML5 validation acts first, so this is covered by the Unit test of `signupSchema` |
```

❌ **Bad example** (states history and the reason for removal):

```markdown
~~Integration for UC-signup-04~~ ← Removed
**Reason for removal**: Cannot be tested because HTML5 validation runs first
```

### Example 2: The implementation approach was changed

✅ **Good example** (describes only the current approach):

```markdown
### Email sending

Generate a link with the link generation API (e.g. `admin.generateLink()`) and send an HTML email through the email delivery service (e.g. Resend).
To keep the HTML template customizable, the built-in email sending of the authentication service (e.g. Supabase Auth) is not used.
```

❌ **Bad example** (compares before and after the change):

```markdown
### Email sending

**Before the change**: Send email through the built-in sign-up API (e.g. `supabase.auth.signUp()`) of the authentication service (e.g. Supabase Auth)
**After the change**: Send HTML email through the link generation API (e.g. `admin.generateLink()`) + email delivery service (e.g. Resend)
**Reason for the change**: Template customizability
```

### Example 3: An issue or "this time" was mentioned

✅ **Good example** (describes only the current specification):

```markdown
## Functional requirements

#### New user registration

**Priority**: P0
```

❌ **Bad example** (mentions an issue and this release):

```markdown
## Functional requirements

#### New user registration (added in issue #1234)

The new registration flow addressed in this release.
```

## "To confirm" marker examples

For the syntax and the 3 rules, see [SKILL.md, "To confirm" marker](../SKILL.md).

✅ Good example (paired with a hypothesis, chapter kept):

```markdown
### Expected scale

Initially, about 100 concurrent connections are expected.
**⚠️To confirm** | hypothesis: around 1,000 MAU 3 months after launch / confirm: the expected number of users and growth outlook.
```

❌ Bad example (no hypothesis, chapter dropped):

```markdown
### Expected scale

**⚠️To confirm**   ← No hypothesis. It is also unclear what to confirm
```

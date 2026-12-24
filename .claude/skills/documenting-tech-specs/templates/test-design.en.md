# TEST_DESIGN.md template (feature, overall)

**Purpose**: Show in one place, for every use case and acceptance criterion in REQUIREMENTS, whether it is tested, at which test level, and what covers it.
This file alone lets you trace "where each requirement is covered". Used in the `docs.lineup: layered` configuration.

**Location**: `docs.layout.test_design` in `.stdd.config.yml` (e.g. `docs/<feature>/TEST_DESIGN.md`).

**Division from the per-layer test designs**: [`API_TEST_DESIGN.md`](./api-test-design.md) holds the row-by-row coverage of operations and business rules, and
[`SCREEN_TEST_DESIGN.md`](./screen-test-design.md) holds the row-by-row coverage of screen logic. This document refers to those rows as what covers each item, and
directly holds only the E2E tests.

## Chapter outline

| Chapter | Content | Applies |
| --- | --- | --- |
| 1. Use cases | Test levels and coverage for each use case | Always |
| 1.1 Coverage of acceptance criteria | For each acceptance criterion, which row or test covers it | Always |
| 1.2 E2E scenarios | Steps that make the behavior of a use case concrete with screen IDs | If a use case has E2E |
| 1.3 Coverage of cross-feature rules | The cross-feature rules in the common requirements that this feature covers | If applicable |
| 2. Not tested | Matters not tested for the feature as a whole | Always |

## Template structure

````markdown
# [Feature name] Test design

> Shows what covers every use case and acceptance criterion in [`REQUIREMENTS.md`](./REQUIREMENTS.md).
> The per-layer test designs are [`API_TEST_DESIGN.md`](./API_TEST_DESIGN.md) and [`SCREEN_TEST_DESIGN.md`](./SCREEN_TEST_DESIGN.md).

## 1. Use cases

| Use case | Priority | E2E | Integration | Unit | Test reference | Rationale |
| --- | --- | --- | --- | --- | --- | --- |
| UC-<feature>-01 | P0 | ✅ | ✅ | ✅ | E2E: `e2e/order.spec.ts::[UC-<feature>-01] creates an order` (1.2) / API_TEST_DESIGN 1.1, SCREEN_TEST_DESIGN 2 | A main path that spans multiple layers |
| UC-<feature>-02 | P1 | ❌ | ✅ | ✅ | The BR-<feature>-02 row in API_TEST_DESIGN 3 | The per-layer tests are enough to cover all branches |

### 1.1 Coverage of acceptance criteria

| Acceptance criterion | Summary | Covered by |
| --- | --- | --- |
| UC-<feature>-01 acceptance criterion 1 | [Summary of the criterion] | AT-06 in API_TEST_DESIGN 3 |
| UC-<feature>-01 acceptance criterion 2 | [Summary of the criterion] | ST-06 in SCREEN_TEST_DESIGN 2. E2E is step 4 of 1.2 |
| UC-<feature>-02 acceptance criterion 1 | [Summary of the criterion] | Dedicated test: `tests/integration/order.test.ts::TODO` |

### 1.2 E2E scenarios

#### UC-<feature>-01

| # | Action | Expected result |
| --- | --- | --- |
| 1 | (Precondition) Logged in as [role] with [screen] open | UI-<feature>-01 is displayed |
| 2 | On UI-<feature>-01, enter [type of data] in I-01 | B-01 becomes enabled |
| 3 | On UI-<feature>-01, press B-01 | Navigates to UI-<feature>-02 |

### 1.3 Coverage of cross-feature rules

| Rule | Why it applies | Covered by | Test level |
| --- | --- | --- | --- |
| [Rule in the common requirements] | [This feature has an operation the rule applies to] | [Step 3 of UC-<feature>-01 in 1.2] | E2E |

## 2. Not tested

| Item | Reason |
| --- | --- |
| [Matter not verified] | [Low frequency, already covered at a lower level, etc.] |

Template version: 1.0
````

## Writing criteria

- **List every use case in REQUIREMENTS §2.1 in chapter 1, one per row, and every acceptance criterion in 1.1, one per row.** Do not delete a row that is not tested;
  write the reason in the Rationale column or in Covered by. Refer to use cases by ID and do not duplicate their names (REQUIREMENTS is the single source of truth for names).
- **Carry over the Priority from REQUIREMENTS as is.** Choose test levels according to §4 of the methodology (E2E is required for P0, etc.).
- **Write a reference to an acceptance criterion as "use case ID + acceptance criterion number"** (projects that use acceptance criterion IDs write `AC-<feature>-NN-k`).
  Write what covers it as a row ID in a per-layer test design, and do not create duplicate tests. For an acceptance criterion not tied to any row, either cover it with a dedicated test or return it to the design as a design omission.
- **This document holds the E2E test references.** Each row of the per-layer test designs holds the Integration and Unit test references; this document only refers to them.
- **Write the steps in 1.2 with screen IDs (`UI-` `I-` `B-`) for actions and expected results.** Do not write text or selectors (text belongs in chapter 4 of SCREEN_DESIGN, selectors in the test code).
  Match the "#" numbers to the step numbers of the behavior in REQUIREMENTS.
- **Gather what is not tested in chapter 2 of this document.** The per-layer test designs do not have a chapter for it.

## What not to write here (division of responsibility)

- The text of use cases and acceptance criteria → `REQUIREMENTS.md`
- Row-by-row coverage of operations and business rules → `API_TEST_DESIGN.md`
- Row-by-row coverage of screen logic → `SCREEN_TEST_DESIGN.md`
- Implementation details such as test data and selectors → test code

## Template history

The version in the last row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Initial version | — |

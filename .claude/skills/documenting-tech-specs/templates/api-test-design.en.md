# API_TEST_DESIGN.md template (feature, backend)

**Purpose**: For each row of [`API_DESIGN.md`](./api-design.md) (pair of operation and code, state transition, feature rule, other process flow),
define in one row at which test level and by which test it is covered. Used in the `docs.lineup: layered` configuration.

**Location**: `docs.layout.api_test_design` in `.stdd.config.yml` (e.g. `docs/<feature>/API_TEST_DESIGN.md`). Create it as a pair with `API_DESIGN.md`.

**Division from the overall test design**: [`TEST_DESIGN.md`](./test-design.md) holds what covers each use case and acceptance criterion, the E2E scenarios, and what is not tested.

## Chapter outline

| Chapter | Corresponding API_DESIGN chapter | Unit of a row |
| --- | --- | --- |
| 1. Operations | 1. Operations | In a section per operation, one row for each code it can return |
| 2. State transitions | 2. State transitions | One row per transition (TR). "None" for a feature without any |
| 3. Feature rules | 3. Feature rules | One or more rows per business rule |
| 4. Other process flows | 4. Other process flows | One row per flow (FL) |

## Template structure

````markdown
# [Feature name] API test design

> Lists every row of [`API_DESIGN.md`](./API_DESIGN.md), one per row. The overall test design is [`TEST_DESIGN.md`](./TEST_DESIGN.md).

## 1. Operations

### 1.1 `createOrder`

| ID | Target | What is verified | Integration | Unit | Test reference | Rationale |
| --- | --- | --- | --- | --- | --- | --- |
| AT-01 | `XXX-0001` | 201, `code`, the shape of `data`, the state after persistence | ✅ | ❌ | TODO | Conformance to the API shape is verified by Integration |
| AT-02 | `XXX-0002` | A resend with the same key returns the already created target with this code | ✅ | ❌ | TODO | Kept as a separate test from AT-01 (a single test cannot detect a mix-up) |
| AT-03 | `XXX-1001` | Rejected on [rejection condition], and the data does not change | ✅ | ✅ | TODO | The check by Unit, the response by Integration |
| AT-04 | `XXX-9800` | 401 and `AUTH_REQUIRED` when not authenticated | ✅ | ❌ | TODO | Range covered by the shared authentication |

## 2. State transitions

None (chapter 2 of API_DESIGN is "None")

<!-- For a feature that has state transitions, delete the line above and place the following table -->

| ID | Target | What is verified | Integration | Unit | Test reference | Rationale |
| --- | --- | --- | --- | --- | --- | --- |
| AT-05 | TR-01 | Saved as draft when the preconditions are met; no transition when they are not | ✅ | ❌ | Covered by AT-01 | Do not create duplicate tests for the same verification |

## 3. Feature rules

| ID | Target | What is verified | Integration | Unit | Test reference | Rationale |
| --- | --- | --- | --- | --- | --- | --- |
| AT-06 | BR-<feature>-01 | Every row of the decision table (allow, and each rejection code) | ❌ | ✅ | TODO | The check is a pure function, covered exhaustively by Unit |
| AT-07 | BR-<feature>-02 | Boundary values (the boundary and the values on either side), null, empty | ❌ | ✅ | TODO | Separate rows for different aspects of the same rule |

## 4. Other process flows

| ID | Target | What is verified | Integration | Unit | Test reference | Rationale |
| --- | --- | --- | --- | --- | --- | --- |
| AT-08 | FL-<feature>-01 | [From trigger to completion] | ✅ | ✅ | TODO | |

Template version: 1.0
````

## Writing criteria

- **List every row of API_DESIGN.** Place one or more rows for each code of each operation, each transition (TR), each business rule (BR) and
  each other process flow (FL). Do not delete a row that is not tested; mark it `❌` and write the reason in the Rationale column.
- **Number every row `AT-NN`** (sequential across the whole file; do not renumber when a row is deleted).
- **In the test code, include the row ID and the target ID in the test name** (e.g. `[AT-03] [UC-<feature>-01] returns XXX-1001 when out of stock`).
  Match the ID format to `traceability.patterns.test_tag` in `.stdd.config.yml`.
- **Write test references as "file path::test name".** Write `TODO` while the test is not implemented, and fill it in during implementation. When another row's test covers it, write
  "Covered by AT-NN", and do not create duplicate tests for the same verification.
- **For rejection and failure rows, also verify what does not happen** (data, record counts and update timestamps do not change, and no side effects occur).
- **In Integration, verify both the code and the HTTP status.**
- For an operation whose Idempotency or Concurrency control is "Yes", verify that behavior in the row for the resend or conflict code.

## What not to write here (division of responsibility)

- What covers the use cases and acceptance criteria, the E2E scenarios, what is not tested → `TEST_DESIGN.md`
- Coverage of screen logic → `SCREEN_TEST_DESIGN.md`
- Conditions for codes, checks of business rules → `API_DESIGN.md`
- Implementation details such as test data and setup → test code

## Template history

The version in the last row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Initial version | — |

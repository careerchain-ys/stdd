# SCREEN_TEST_DESIGN.md template (feature, frontend)

**Purpose**: For each row of [`SCREEN_DESIGN.md`](./screen-design.md) (screen items, validation, events, response handling), define in one row
at which test level and by which test it is covered. Used with `docs.lineup: layered`.

**Location**: `docs.layout.screen_test_design` in `.stdd.config.yml` (e.g. `docs/<feature>/SCREEN_TEST_DESIGN.md`). Create it as a pair with `SCREEN_DESIGN.md`.

**Division with the overall test design**: What covers each use case and acceptance criterion, the E2E scenarios, and what is not tested belong to [`TEST_DESIGN.md`](./test-design.md).

## Chapter outline

| Chapter | Corresponding SCREEN_DESIGN chapter | Row unit |
| --- | --- | --- |
| 1. Screen items | 2. Screen items | One row per item that has a condition on visibility, enabled state or initial value, or that displays a processed value |
| 2. UI logic | 3. UI logic | One row for every VA, EV and RS |

## Template structure

````markdown
# [Feature name] screen test design

> Lists the rows of [`SCREEN_DESIGN.md`](./SCREEN_DESIGN.md) to be tested, one row each. The overall test design is [`TEST_DESIGN.md`](./TEST_DESIGN.md).

## 1. Screen items

| ID | Target | What is verified | Integration | Unit | Test reference | Rationale |
| --- | --- | --- | --- | --- | --- | --- |
| ST-01 | B-01 | Shown or hidden depending on permission | ❌ | ✅ | TODO | Visibility control is checked at the component level |
| ST-02 | I-04 | Fallback display for 0 items | ❌ | ✅ | TODO | Text is in 4 of SCREEN_DESIGN |

## 2. UI logic

| ID | Target | What is verified | Integration | Unit | Test reference | Rationale |
| --- | --- | --- | --- | --- | --- | --- |
| ST-03 | VA-01 | [Summary of the rule] | ❌ | ✅ | TODO | The screen's reaction is in the EV-01 row |
| ST-04 | EV-01 | Evaluation of VA-01 and switching whether B-01 is enabled | ❌ | ✅ | TODO | |
| ST-05 | EV-02 | Enters the submitting state and calls `createOrder` | ✅ | ✅ | TODO | Behavior after the response is in the RS rows |
| ST-06 | RS-01 | Transition and toast when `XXX-0001` is received | ❌ | ✅ | TODO | |
| ST-07 | RS-02 | Presentation when `XXX-0002` is received | ❌ | ✅ | TODO | Use a separate test from RS-01 |
| ST-08 | RS-06 | Leaves the submitting state and keeps the input when a common code is received | ❌ | ✅ | TODO | The common default display itself is checked in the shared component |

Template version: 1.0
````

## Writing criteria

- **List every VA, EV and RS in 3 of SCREEN_DESIGN.** Do not delete rows that are not tested; mark them `❌` and write the reason in the Rationale column.
- **In chapter 1, include only items that have a condition or processing.** Items with neither are not covered; say so in one line at the start of the chapter.
- **Give every row an `ST-NN`** (sequential across the whole file; do not renumber when a row is deleted).
- **In test code, include the row ID and the target ID in the test name** (e.g. `[ST-06] [UC-<feature>-01] goes to the list after successful creation`).
- **Write the test reference as "file path::test name".** Use `TODO` until it is implemented, and write "Covered by ST-NN" when another row covers it.
- **EV rows check from the trigger to the API call, and RS rows check the behavior for the code received.** Do not mix changes that do not wait for a response and behavior after the response in the same row.
- For RS rows that handle a kind of success result (0 items, already created target returned, etc.), use a separate test from the row for ordinary success.

## What not to write here (division of responsibility)

- What covers use cases and acceptance criteria, E2E scenarios, what is not tested → `TEST_DESIGN.md`
- Coverage of API operations and business rules → `API_TEST_DESIGN.md`
- Screen specification → `SCREEN_DESIGN.md`
- Implementation details such as selectors and test data → test code

## Template history

The version in the latest row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Initial version | — |

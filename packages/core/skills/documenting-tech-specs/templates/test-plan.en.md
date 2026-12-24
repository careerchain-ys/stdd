# TEST_PLAN.md template (feature)

**Purpose**: The test strategy of a feature (one screen as the unit). Maps both the **use cases in REQUIREMENTS** and the **logic design in TECH_DESIGN** to test levels (E2E / Integration / Unit) without omission.

**Location**: `docs/<app>/<path>/TEST_PLAN.md` (follows `docs.layout.test_plan` in `.stdd.config.yml`)

## Chapter outline

| Chapter | Content | Applies |
| --- | --- | --- |
| 1. Test strategy by use case | All use cases in REQUIREMENTS §2.1 × test level × rationale | Always |
| 2. Test strategy by process flow | Other process flows in TECH_DESIGN §4.2 × test level × rationale | When TECH_DESIGN has §4.2 |

- **Two pillars of completeness**: cover **both** the use cases in REQUIREMENTS (§1) and the other process flows in the TECH_DESIGN logic design (§2) without omission.
- Write the **rationale** for choosing / not choosing each level.

## Template structure

````markdown
# [Feature name] Test plan

> For business requirements see [`REQUIREMENTS.md`](./REQUIREMENTS.md); for the technical design see [`TECH_DESIGN.md`](./TECH_DESIGN.md).

## 1. Test strategy by use case

List **every use case in REQUIREMENTS §2.1, one per row** (**the target ID matches the `**ID**:` line in REQUIREMENTS §2.1**; use the same use case name and carry over the Priority too).
The basic mapping is: **behavior (steps) → the skeleton of the E2E test**, **acceptance criteria (EARS) → covered by Unit / Integration**.

| Target ID | Use case (REQUIREMENTS §2.1) | Priority | E2E | Integration | Unit | Rationale |
| --- | --- | --- | --- | --- | --- | --- |
| UC-<feature>-01 | [Use case name] | P0 | ✅ | ✅ | ✅ | Critical path, directly tied to the business, integrates multiple systems |
| UC-<feature>-02 | [Use case name] | P1 | ⚠️ Consider | ✅ | ✅ | High frequency; Integration is required; decide on E2E by cost |
| UC-<feature>-03 | [Use case name] | P2 | ❌ | ⚠️ | ✅ | Low frequency; Unit is sufficient |

> **ID tags in test code (required)**: include the target ID in brackets in the title of each test (e.g. `describe('[UC-<feature>-01] …')`). This is framework-independent, can be found with grep, appears in test reports, and becomes the "test link" in the traceability audit. If no test carries an ID that is planned (✅), it is detected as a "missing test implementation".

> Turn the main conditions of the acceptance criteria (EARS) (exceptions, boundaries, data constraints) into verification points in the rationale column of the corresponding Unit / Integration tests.

## 2. Test strategy by process flow

> Only when TECH_DESIGN has §4.2 "Other process flows". List each process flow, one per row (delete this chapter if there are none).

| Target ID | Process flow (TECH_DESIGN §4.2) | E2E | Integration | Unit | Rationale |
| --- | --- | --- | --- | --- | --- |
| FL-<feature>-01 | [Process flow name] | ❌ | ✅ | ✅ | Batch / internal logic; boundary values are covered exhaustively by Unit |

Template version: 1.0
````

## Writing criteria

- **Match the target IDs and use case names to REQUIREMENTS §2.1, and list every use case without omission, one per row** (so that REQUIREMENTS ↔ TEST_PLAN can be traced 1:1 mechanically by ID). Carry over the Priority from REQUIREMENTS too.
- **When TECH_DESIGN has §4.2 Other process flows, list every flow (target ID `FL-<feature>-NN`) in §2, one per row** (so that the TECH_DESIGN logic design ↔ TEST_PLAN can also be traced 1:1 by ID).
- **Tag the titles in the test code with the target ID** (`[UC-<feature>-NN]` / `[FL-<feature>-NN]`). Matching the plan with the actual tests by ID mechanically detects omissions and orphan tests.
- Map by role: **behavior (steps) → E2E, acceptance criteria (EARS) → Unit / Integration**.
- Show the choice of test level as "✅ Do / ⚠️ Consider / ❌ Not needed", and do not leave the rationale column empty.
- Tie the verification points of the logic design (aggregation formulas, boundary values) to the rationale of the corresponding Unit / Integration tests.

## What not to write here (division of responsibility)

- The use cases themselves (behavior + acceptance criteria) → `REQUIREMENTS.md`
- Logic design and screen items → `TECH_DESIGN.md`
- Test implementation code → the test files themselves

## Template history

The version in the last row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Started versioning (the content at this point is 1.0) | Add "Template version: 1.0" at the end of the document |

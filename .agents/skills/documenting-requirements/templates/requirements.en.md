# REQUIREMENTS.md template (feature)

**Purpose**: Define a feature's requirements in three layers, "business requirements → functional requirements → non-functional requirements", as the primary input for everything that follows (TECH_DESIGN / tests / code).

**Location**: `docs/<app>/<path>/REQUIREMENTS.md`

## Chapter outline (three layers + core/extension)

Order the chapters as **business requirements → functional requirements → non-functional requirements**.
**Split the functional requirements into a "core" that applies to any kind of application and "extensions" that depend on the nature of the feature** (so that the outline does not depend on a particular application or tech stack).

| Category | Section | Applies |
|---|---|---|
| Business requirements [core] | Problem to solve, target users, business goals | Always |
| Functional requirements: core | Use cases (behavior + acceptance criteria), business rules | Always |
| Functional requirements: extension | Metric definitions / UI and screens / external interfaces | **Only features it applies to (otherwise omit the whole chapter)** |
| Non-functional requirements [core] | Performance, availability, security, accessibility, etc. | Always |
| Out of scope [core] | Items not addressed | Always |

**When the extension chapters apply**:

- **Metric definitions** … features with aggregation, analysis or KPIs (dashboards, etc.)
- **UI/UX and screens** … features with screens (not needed for APIs or batch jobs)
- **External interfaces** … features with external system integration or APIs

> The core chapters alone make a complete requirements definition. The extension chapters isolate the parts that depend on the kind of application; leave them out of features they do not apply to.

## What each notation is for (important)

Write a use case in two parts: **behavior (numbered steps) + acceptance criteria (EARS)**. When conditions combine, add a **decision table** to the acceptance criteria.

- **Behavior → numbered steps (1. 2. 3. …)**: The main flow of user operations and system responses. **State the subject of each step** ("The user ...", "The system ..."). This becomes the skeleton of the E2E test. Keep it abstract (business language); test data and selectors belong in the test code.
- **Acceptance criteria and constraints → EARS**: The detailed conditions, exceptions and data constraints the flow must satisfy. Do not repeat the steps; cover exceptions, boundaries and cross-cutting rules.
- **Combinations of conditions and boundaries → decision table**: For cases such as "a coupon or points can be used", where a sentence does not settle the combination (whether both can be used at once). Each row is one acceptance criterion and becomes a test case as is.

## Template structure

````markdown
# [Feature name] Requirements

> The overall requirements in [`docs/common/REQUIREMENTS.md`](../../common/REQUIREMENTS.md) are assumed.

## 1. Business requirements

### 1.1 Problem to solve
(The business problem this feature solves. Why)

### 1.2 Target users / usage scenarios
(Who uses it, and in what situations)

### 1.3 Business goals
(The decisions and KPIs this feature supports. 3 to 5 items)

## 2. Functional requirements

### 2.1 Functional requirements by use case

Create a heading for each use case (a unit of what the user achieves), write the **traceability ID** + Priority directly below it,
and write both the **behavior (steps)** and the **acceptance criteria and constraints**.

**The heading is descriptive text only** (do not put sequence numbers such as `UC1.` in the heading). Put the stable ID `UC-<feature>-NN` (`<feature>` is
the feature slug, `NN` is a sequence number) on the `**ID**:` line directly below the heading. Carry this ID through TECH_DESIGN, TEST_PLAN, the tests and the implementation
so that correspondence and gaps can be traced mechanically (→ "Traceability" in the methodology). **The ID is separate from the name and does not change when the name does**.

#### [Use case name]

**ID**: UC-<feature>-01 / **Priority**: P0

**Behavior (steps)**

1. The user (is in the prerequisite state / performs an operation)
2. The system ...
3. The user ...
4. The system ...

**Acceptance criteria and constraints**

```
[WHEN]  When ..., the system shall ...
[IF]    If ..., then the system shall ...
[WHERE] Where ..., the system shall ...
```

**Decision table**  [Only for use cases with combinations of conditions or boundaries. Omit otherwise]

| ID | [Condition A] | [Condition B] | Result |
| --- | --- | --- | --- |
| AC-<feature>-01-4 | Yes | No | The system shall ... |
| AC-<feature>-01-5 | No | Yes | The system shall ... |
| AC-<feature>-01-6 | Yes | Yes | ⚠️To confirm (hypothesis: ... / confirm: ...) |
| AC-<feature>-01-7 | No | No | The system shall ... |

### 2.2 Business rules / constraints

Rules that apply across the feature and always hold (excluding soft-deleted records, noting the use of a proxy population, etc.). With `docs.lineup: layered`, give each rule a heading and an
**ID** (`BR-<feature>-NN`). The feature rules section of API_DESIGN uses this ID to describe how the rule is realized.

#### [Rule name]

**ID**: BR-<feature>-01

```
[ALWAYS] The system shall ...
```

### 2.3 Metric definitions (KPI definition table)  [Extension: only features with aggregation or analysis. Otherwise omit the whole chapter]

| Metric | Definition (What) | Calculation logic | Data source | Approximation / proxy | Note displayed |
|------|------|------|------|------|:---:|
| | | | | | |

### 2.4 UI/UX and screens  [Extension: only features with screens. Otherwise omit the whole chapter]

- [Wireframe list](./wireframes/index.html)

| Screen | State | WF |
|------|------|----|
| [Screen name] | Normal / Empty / Error | [Screen](./wireframes/[screen].html) |

#### Display elements

| Element | Description |
|------|------|
| | |

> The display design for each screen state (normal / empty / loading / error) is covered in TECH_DESIGN.md (Screen items).

### 2.5 External interfaces  [Extension: only features with integrations or APIs. Otherwise omit the whole chapter]

(An overview of external system integrations and API inputs/outputs from a business viewpoint. Protocol and schema details go in TECH_DESIGN)

## 3. Non-functional requirements

(Only the quality attributes specific to this feature. For shared ones, refer to common §6. If there are no specific requirements, state "Follows common")

## 4. Out of scope

- (Items this feature does not address / items that belong to another feature)

Template version: 1.1
````

## Notation rules

### Behavior → numbered steps

- Use `1. 2. 3. …` to describe the main flow of user operations and system responses (happy path + main branches). One use case = one main flow.
- **State the subject of each step** ("The user does ...", "The system does ..."). The subject distinguishes user operations from system responses.
- Write the prerequisite state in the first step (e.g. "1. The user is authorized and has reached the dashboard").
- **Keep it abstract (business language)**. Leave test data, selectors and implementation details to the test code. The steps then serve as the skeleton of the E2E test as they are.

### Acceptance criteria and business rules → EARS (5 patterns)

| Pattern | Form |
|---|---|
| Always | The system shall ... |
| Event (WHEN) | When ..., the system shall ... |
| State (WHILE) | While ..., the system shall ... |
| Unwanted behavior (IF / THEN) | If ..., then the system shall ... |
| Option (WHERE) | Where ..., the system shall ... |

- Do not repeat the behavior (steps); EARS covers exceptions, boundaries, data constraints and cross-cutting rules.
- Each requirement is observable and verifiable (granular enough to map to one test). Vague words (appropriately / correctly / properly) are not allowed.

### Combinations of conditions and boundaries → decision table

- Write a table with condition columns and a result column, one row per combination of conditions. In prose, the handling of combinations is left undecided, and whoever writes the tests or the implementation (including AI) silently decides it.
- Put the acceptance criterion ID (`AC-<feature>-NN-k`) in the first column. `k` is the position of the criterion counted from the top among that use case's acceptance criteria (EARS lines and decision table rows). Do not create a separate ID scheme for decision tables.
- Do not leave a row blank when its result cannot be decided; place a "To confirm" marker together with a hypothesis. Do not approve while "To confirm" rows remain.
- If there are too many combinations, put representative examples in the table and write the properties that hold overall as invariants with EARS `[ALWAYS]` (verify them with property-based tests).
- A decision table is a place for the What; do not write the How, such as schemas or types (→ methodology §3.5).

## Writing criteria checklist (run after writing)

```
□ The core chapters (business requirements / use cases + business rules in the functional requirements / non-functional requirements / out of scope) are all present
□ Extension chapters (metric definitions, UI/UX, external interfaces) are present only for features they apply to. Unneeded ones are omitted as whole chapters
□ The three layers, business, functional and non-functional requirements, are all present (stated even when the non-functional requirements are "Follows common")
□ Every use case has a traceability ID (`**ID**: UC-<feature>-NN` directly below the heading) + Priority + behavior (numbered steps with explicit subjects) + acceptance criteria (EARS)
□ UC IDs are unique and sequential within the feature. They are separate from names and stay stable through renames (the heading does not contain the ID)
□ The behavior steps stay at the main flow (abstract), with no test data or selectors mixed in
□ The acceptance criteria (EARS) cover exceptions, boundaries and data constraints (edge cases are integrated with IF/WHERE)
□ Use cases with combinations of conditions use a decision table, and each row has an acceptance criterion ID. No "To confirm" rows remain
□ For features with metrics, the metric definition table in §2.3 is filled in (calculation / data source / proxy note)
□ Approximate and proxy metrics are explicitly marked "Note displayed = required"
□ There is no history, background or version description (reuse the SSoT violation grep; the "Template version" line at the end is excluded)
□ In the layered lineup, every business rule has an ID (`BR-<feature>-NN`)
```

## What not to write here (division of responsibility)

- Logic design, aggregation implementation, screen item × validation × DB mapping → **TECH_DESIGN.md** (**API_DESIGN.md** / **SCREEN_DESIGN.md** in the layered lineup)
- Table definitions → common **TABLE_DEFINITION.md** / API design → common **API_SPEC.md**
- Test strategy → **TEST_PLAN.md** (**TEST_DESIGN.md** and the per-layer test designs in the layered lineup) / E2E test implementation details (test data, selectors, step implementation) → **test code**
- Code details such as references to implementation files, function names and class names
- History, background, "this change" (SSoT principle)

## Template history

The version in the last row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Started version management (the content at this point is 1.0) | Add "Template version: 1.0" to the end of the document |
| 1.1 | Added decision tables to the acceptance criteria (one row per combination of conditions or boundary, each row with an acceptance criterion ID) | Convert any acceptance criteria that describe combinations in prose into decision tables. If there are none, only change the version line to 1.1 |

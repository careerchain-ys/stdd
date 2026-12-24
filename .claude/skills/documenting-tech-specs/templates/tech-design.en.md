# TECH_DESIGN.md template (feature)

**Purpose**: The technical design of a feature (one screen as the unit). Defines the overview, design decisions, screen items, logic design, error handling and non-functional requirements **at a granularity from which an implementer (human / AI) can write the logic**.

**Location**: `docs/<app>/<path>/TECH_DESIGN.md` (follows `docs.layout.tech_design` in `.stdd.config.yml`)

## Chapter outline

| Chapter | Content | Applies |
| --- | --- | --- |
| 1. Overview | Purpose, scope, **use cases covered**, **APIs used**, references | Always |
| 2. Key design decisions | Decisions **specific** to this feature (choice + reason) | Optional (omit the whole chapter if there are none) |
| 3. Screen items | UI × validation × DB mapping + screen states | Required for screen features / omitted for non-screen features |
| 4. Logic design | Logic by use case (always) + other process flows (optional) | Always (core) |
| 5. Error handling | How this feature handles API / processing failures | Always |
| 6. Non-functional requirements | How performance, security and so on are achieved | Optional (only when REQUIREMENTS states them) |

**Refer to common for cross-cutting elements** (do not redefine them):

- Data structures → [`TABLE_DEFINITION.md`](../../common/TABLE_DEFINITION.md)
- API contract → [`API_SPEC.md`](../../common/API_SPEC.md)
- Overall structure and stack → [`ARCHITECTURE.md`](../../common/ARCHITECTURE.md)

**Do not write the test strategy in this document** → put it in [`TEST_PLAN.md`](./test-plan.md) in the same directory.

## About implementation code

**Do not write real code (implementations of functions / components / Server Actions).** Pseudocode, type signatures, interfaces and formulas are allowed as design information. Express the logic design as "steps, pseudocode and formulas".

## Template structure

Delete the chapters you do not need (those with an applicability condition, such as 2 / 3 / 6).

````markdown
# [Feature name] Technical design

> For business requirements see [`REQUIREMENTS.md`](./REQUIREMENTS.md); for the test strategy see [`TEST_PLAN.md`](./TEST_PLAN.md).
> For data structures see [`TABLE_DEFINITION.md`](../../common/TABLE_DEFINITION.md); for APIs see [`API_SPEC.md`](../../common/API_SPEC.md).

## 1. Overview

- **Purpose**: (what this feature achieves)
- **Scope**: (in scope / out of scope)
- **References**: tables used [`users`, `applies`, etc.] (pointing to `TABLE_DEFINITION.md` in common)

### 1.1 Use cases covered

List each use case in REQUIREMENTS and map it to the design in this document that realizes it (prevents design omissions).
**The requirement ID (`UC-<feature>-NN`) must match the `**ID**:` line directly under the heading in REQUIREMENTS §2.1**. This column becomes the
"design link" in the traceability audit (a UC missing from this table is detected as a design omission).

| Requirement ID | Use case (REQUIREMENTS §2.1) | Priority | Realized by |
| --- | --- | --- | --- |
| UC-<feature>-01 | [Use case name] | P0 | §4.1 Logic by use case / §3 Screen items |
| UC-<feature>-02 | [Use case name] | P1 | §4.1 Logic by use case |

### 1.2 APIs used

List the APIs this feature uses and link to their definitions in `API_SPEC.md` (delete this section for a feature with no API).

| API | Usage | Use case ID | Definition |
| --- | --- | --- | --- |
| `POST /api/...` | [Usage] | UC-<feature>-01 | [API_SPEC](../../common/API_SPEC.md) |

## 2. Key design decisions

> Only decisions **specific** to this feature. Shared policies follow ARCHITECTURE. Delete this chapter if there are no decisions.

### Decision 1: [Topic]

- **Choice**: ...
- **Reason**: ...

## 3. Screen items

> Only for features with a screen. Delete this chapter for non-screen features (API only / batch / shared components).
> DB columns point to the columns in [`TABLE_DEFINITION.md`](../../common/TABLE_DEFINITION.md) (do not redefine them).

**Operation modes** (input forms only): Create / Edit / View (in View, all items are disabled)

| Item name | Required (condition) | Enabled (condition) | Default value | Input component | Constraints | SELECT definition | DB table.column | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| [Item name] | Create: required / Edit: required | Create: enabled / Edit: disabled | null | Text | maxLen=100 | – | users.name | |
| [Item name] | Optional | Enabled | null | Select | – | S.1 [options] | users.status | |

**Action buttons**

| Button | Visible when | Enabled when | Action |
| --- | --- | --- | --- |
| [Register] | Create / Edit | View: disabled | Save after all validations |

**Validation application rules** (when there is a mode such as saving a draft)

| Type | Final submission | Save draft |
| --- | --- | --- |
| Required check | ✅ | ❌ |
| Type / length / format / range check | ✅ | ✅ |

(SELECT options refer to the shared definition by the reference ID `S.x`. For DB columns, the definition in `TABLE_DEFINITION.md` is authoritative)

**Screen states** (display states of the whole screen)

| State | Display |
| --- | --- |
| Normal | [Show the items and data] |
| Empty (0 records) | [Text for the empty state / alternative display] |
| Loading | [Display while fetching] |
| Error | [Display on failure. For the behavior see §5] |

## 4. Logic design

> The core of this feature. Describe aggregation formulas, transformations, domain rules, transaction boundaries, side effects and flows across multiple tables
> as **steps / pseudocode / formulas** (do not write real code). Features with no API (direct DB access and so on) also write them here.

### 4.1 Logic by use case

Describe the logic that realizes each use case in REQUIREMENTS §2.1, **one use case at a time** (tied to the mapping table [Requirement ID] in §1.1; each use case has one logic section). Headings contain descriptive text only. Trace the corresponding requirement ID through the table in §1.1.

#### [Use case name]

1. [Input / trigger]
2. [Fetch]: read [`table`] with [condition (e.g. `deleted_at IS NULL`)]
3. [Transform / aggregate]: [weekly/monthly/yearly bucket aggregation, formulas for approximate metrics, etc.]
4. [Output / persistence / side effects]

```
(Sequence diagram or pseudocode as needed)
Aggregate M = Σ(target) / population   * [Exact] or [Approx.]
```

- **Domain rules / formulas**: [State boundary conditions, rounding, units and null handling explicitly]
- **Transactions / side effects**: [Transaction boundaries, idempotency, external sends (email, etc.)]

### 4.2 Other process flows  [Write if there is feature-specific logic; otherwise omit]

Feature-specific logic not tied directly to a use case (batch / scheduled processing, shared aggregation, internal consistency processing, etc.). Give each flow an identifying name and a **flow ID `FL-<feature>-NN`** (this is the only place where an FL is declared), and map it to the tests by process flow in TEST_PLAN. Put the ID on the `**ID**:` line directly under the heading (the heading contains descriptive text only).

#### [Process flow name]

**ID**: FL-<feature>-01

1. [Trigger / step]
2. ...

## 5. Error handling

> **How this feature handles** API / processing failures. For the error code catalog see [`API_SPEC.md`](../../common/API_SPEC.md).

| Failure case | Detection | Behavior of this feature |
| --- | --- | --- |
| Authentication expired (401) | API response | Redirect to the login screen |
| Validation error (400) | API response | Show an inline error on the relevant item |
| Fetch failure / timeout | API response | Show an error message, prevent a partial crash, offer a way to retry |

## 6. Non-functional requirements

> Only when REQUIREMENTS (feature / common) states non-functional requirements, write **how they are achieved**. Otherwise delete this chapter.

- **Performance**: [Target values and the means of achieving them (indexes / caching, etc.)]
- **Security**: [Means of achieving authentication, authorization and data protection]
- **Accessibility / availability**: [If applicable]

Template version: 1.0
````

## What not to write here (division of responsibility)

- Data structures (table and column definitions) → `TABLE_DEFINITION.md` in common
- API input/output contract and error code catalog → `API_SPEC.md` in common
- Overall structure and technology stack → `ARCHITECTURE.md` in common
- Test strategy → `TEST_PLAN.md` in the same directory
- Use cases (behavior + acceptance criteria) → `REQUIREMENTS.md`
- Concrete implementation code of functions / methods (pseudocode and type interfaces are allowed)
- Implementation status checkboxes (`- [ ]` / `✅`), "implemented / newly added" distinctions, and history (SSoT principle)

## Template history

The version in the last row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Started versioning (the content at this point is 1.0) | Add "Template version: 1.0" at the end of the document |

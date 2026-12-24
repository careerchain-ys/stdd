# API_DESIGN.md template (feature, backend)

**Purpose**: Define the **meaning** of the APIs a feature owns (when and why each code is returned, the order of checks, idempotency, concurrency, side effects)
at a granularity from which an implementer can write the logic. Used in the `docs.lineup: layered` configuration.

**Location**: `docs.layout.api_design` in `.stdd.config.yml` (e.g. `docs/<feature>/API_DESIGN.md`). Do not create it for a feature with no API.

**Division from the API shape**: For paths, request and response schemas, HTTP statuses and the set of allowed codes, the single source of truth is
[`API_SPEC.md`](./api-spec-common.md) in common (or a definition file such as OpenAPI). This document does not redefine the shape; it refers to it by
operation name and response code.

**Response codes**: Follow the [response code system](../guides/response-codes.md) (bands, one code per branch, common codes).

## Chapter outline

| Chapter | Content | Applies |
| --- | --- | --- |
| 1. Operations | For each operation: basic information table, response codes, procedure, response specification | Always |
| 2. State transitions | States that span multiple operations (lifecycles) and transition tables | Always (a feature without any writes the single line "None") |
| 3. Feature rules | How the business rules in REQUIREMENTS §2.2 are realized (decision tables and codes) | If there are business rules |
| 4. Other process flows | Processing not tied directly to a use case (batch, scheduled processing, internal consistency processing) | If applicable |
| 5. Design decisions | Decisions specific to this feature | If applicable |

The checks use chapter numbers to identify chapters, so even if you delete a chapter that does not apply, do not renumber the later chapters. Do not delete chapter 2; write "None".

## Template structure

````markdown
# [Feature name] API design

> For requirements see [`REQUIREMENTS.md`](./REQUIREMENTS.md); for the API shape see [`API_SPEC.md`](../common/API_SPEC.md);
> for the test design see [`API_TEST_DESIGN.md`](./API_TEST_DESIGN.md).

## 1. Operations

### 1.1 `createOrder`

| Item | Value |
| --- | --- |
| API | `POST /api/orders` ([API_SPEC](../common/API_SPEC.md)) |
| Kind | Create |
| Use cases | UC-<feature>-01 |
| Authorization | [Summary of who can run it. The check is BR-<feature>-01] |
| Idempotency | [None / Yes: how a resend is identified and which code is returned] |
| Concurrency control | [None / Yes: how the expected value is passed, and the code on conflict] |
| Transaction | [Steps N to M of the procedure are committed in one transaction / Read only] |
| Side effects | [None / Events published, notifications, external API calls. Show where they occur by step number] |

#### Response codes

| Code | commonCode | HTTP | Condition |
| --- | --- | --- | --- |
| `XXX-0001` | – | 201 | [Created successfully] |
| `XXX-0002` | – | 200 | [Returned the target already created with the same key. Omit this row if there is no result the caller needs to distinguish] |
| `XXX-1001` | – | 409 | [Condition for a rejection the user can recover from by correcting the input] (BR-<feature>-02) |
| `XXX-1800` | `VALIDATION_ERROR` | 422 | Request format violation |
| `XXX-9001` | – | 403 | [Condition of insufficient permission] (BR-<feature>-01) |
| `XXX-9800` | `AUTH_REQUIRED` | 401 | Not authenticated |
| `XXX-9820` | `NOT_FOUND` | 404 | [The target does not exist. A target the caller has no permission to read gets the same response] |
| `XXX-9900` | `INTERNAL_ERROR` | 500 | Internal server error |

#### Procedure

1. **Check the create permission**: check BR-<feature>-01; if it is not satisfied, end with `XXX-9001`
2. **Validate the request**: validate against the API_SPEC schema; on a violation, end with `XXX-1800`
3. **Check the preconditions**: check [the state of other resources it depends on]; if not satisfied, end with `XXX-1001`
4. **[What is fetched or derived]**: read [`table`] with [condition], and [formula / transformation]
5. **Persist [entity]**: [What is written. For a deletion, whether it is physical or logical]
6. **Return the response**: return [content] with `XXX-0001`

#### Response specification

- **Lists**: default sort order (define the order down to ties so that it is unique), paging (method, limit, behavior beyond the limit), and the code for 0 records
- **Derived and initial values**: derivation rules and initial values of items that are not obvious from the input (also write when an item becomes null if unspecified)
- **Structure of `details`**: for each code that returns `details`, the key names, their meanings, and the conditions under which optional keys are included

## 2. State transitions

None (no state spans multiple operations)

<!-- For a feature that has states, delete the line above and place the following block for each lifecycle -->

### 2.1 [Lifecycle name]

**Target**: [Which resource's state this is. API_SPEC is the single source of truth for the set of state values]

```mermaid
stateDiagram-v2
    [*] --> draft: createOrder
    draft --> submitted: submitOrder
    submitted --> [*]
```

| ID | Transition | Trigger | Guard | Side effects |
| --- | --- | --- | --- | --- |
| TR-01 | Not created → draft | `createOrder` | BR-<feature>-01 | [None] |
| TR-02 | draft → submitted | `submitOrder` | BR-<feature>-03 | [Send a notification] |

- **Asynchronous runs** [if the feature has asynchronous operations]: how progress is observed, the time limit, who recovers a state stuck midway and when, and rerunning after a failure

## 3. Feature rules

### BR-<feature>-01: [Rule name]

- [How it is realized: the check, and the assignment of results to codes]
- [Boundary conditions, rounding, null handling]

### BR-<feature>-02: [Rule expressed as a decision table]

| Condition A | Condition B | Result |
| --- | --- | --- |
| … | … | Allow |
| … | … | `XXX-1001` |
| … | … | `XXX-9001` |

## 4. Other process flows

#### [Process flow name]

**ID**: FL-<feature>-01

1. [Trigger]
2. [Step]

## 5. Design decisions

- [Chosen design] / **Reason**: [1 to 2 lines]

Template version: 1.0
````

## Notation rules

- **Write processing as steps and formulas.** Do not write implementation code, function names or class names.
- **Refer to operations by operation name**, and do not redefine request and response structures.
- **Choose the Kind from the following vocabulary** (if more than one applies, write them all): `Read (single)` / `Read (list)` / `Read (aggregate)` / `Create` / `Update` /
  `Delete` / `State transition` / `Asynchronous run` / `Streaming` / `File transfer` / `Export`.
- **The 8 rows of the basic information table are required for every operation.** Do not delete a row that does not apply; write "None". This distinguishes "None" from a forgotten entry.
  An operation whose Idempotency or Concurrency control is "Yes" has the resend or conflict code in its response code table.
- **The response code table lists every code the operation can return.** Success cases are also split by type of result
  ([response code system §3.2](../guides/response-codes.md)). Common codes also get their own rows, with the feature's own numbers.
- **The order of steps in the procedure matches the order of checks in the implementation.** Where changing the order would change the code returned, this order is authoritative.
  For a step that ends by returning a response, write the code it returns.
- **A target the caller has no permission to read gets the same response as a target that does not exist.** Use 403 only when the target is allowed to be visible but the operation is refused.
- **Number the rows of the state transition tables `TR-NN`** (sequential across the whole of chapter 2; do not renumber when a row is deleted). An operation whose Kind is State transition, Asynchronous run or
  Streaming appears in the Trigger column of one of the transition tables.
- **The section headings under Feature rules are the business rule IDs in REQUIREMENTS §2.2.** REQUIREMENTS is the single source of truth for the rule text; this document writes only how the rule is realized.
  The order of rows in a decision table is the order of evaluation, and each rejection row is assigned a different code.
- **IDs of other process flows (`FL-<feature>-NN`) are declared only in chapter 4 of this document** (the `**ID**:` line directly under the heading).
- **Write an ID in a field that calls for an ID.** Do not replace it with a reference such as "same as above" or "see §N".

## Writing criteria checklist

```
□ Every operation has a section in chapter 1, and the 8 rows of the basic information table are filled in ("None" if not applicable)
□ The Kind is chosen from the defined vocabulary
□ Every operation has "Response codes" and "Procedure", and the steps of the procedure that end the processing state a code
□ Success cases have a different code for each type of result (0 records in a list, returning an already created target in an idempotent create, an update with identical values, etc.)
□ For operations whose Idempotency or Concurrency control is "Yes", the resend or conflict code is in the table
□ The response for a target the caller has no permission to read is NOT_FOUND, distinguished from the 403 for insufficient permission
□ The response specification of an operation that returns a list has a unique sort order, paging, and the code for 0 records
□ Feature-specific codes fall within serial numbers 001-799 and common codes within 800-999 (the numeric part has 4 digits)
□ Chapter 2 has either the single line "None" or, for each lifecycle, a state diagram and a transition table (TR-NN numbered sequentially)
□ Every business rule (REQUIREMENTS §2.2) has a section in chapter 3, and the results of its checks are written as codes
□ Shapes that are in API_SPEC (schemas, sets of allowed values) are not duplicated
□ There is no history or implementation status (SSoT principle)
□ "Template version: X.Y" is at the end, and that version is in this template's history
```

## What not to write here (division of responsibility)

- Paths, schemas, the list of HTTP statuses, the set of allowed codes → `API_SPEC.md` in common
- Table and column definitions → `TABLE_DEFINITION.md` in common
- Screen behavior and text for the codes received → `SCREEN_DESIGN.md`
- Test coverage → `API_TEST_DESIGN.md` and `TEST_DESIGN.md`
- The text of use cases, acceptance criteria and business rules → `REQUIREMENTS.md`

## Template history

The version in the last row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Initial version | — |

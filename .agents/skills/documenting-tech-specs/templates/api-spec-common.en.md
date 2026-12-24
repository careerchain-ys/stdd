# API_SPEC.md template (common)

**Purpose**: Gather the project's API specification (input/output contract). The SSoT of the API contract is either this document or the contract code whose location this document gives, not both. Each feature's `TECH_DESIGN.md` **refers to** this document and does not redefine endpoints.

**Location**: `docs/common/API_SPEC.md` (follows `docs.layout.common_api_spec` in `.stdd.config.yml`)

## Chapter outline

- Write it as OpenAPI / Swagger-style **Markdown tables** (not actual YAML).
- For each endpoint: **path / method / summary / parameters / request / response / errors**.
- Not limited to REST: RPC / Server Actions / GraphQL and so on can be expressed in the same format, per operation.
- In a **setup without an API** (e.g. the frontend reads the DB directly), this document may simply state "Not applicable".

**Where the SSoT is** (→ methodology §3.5):

- If the API contract is held in contract code (OpenAPI, schema definitions), write its path on the `**SSoT**:` line at the top and generate the listings in this document from the code. Do not copy them by hand.
  Commit the generated document and detect drift from the code in the project's CI. `trace-audit.sh` reports it as a gap when the file named on the `**SSoT**:` line does not exist.
- If there is no contract code (including the stage where the API contract is decided before the code), the listings in this document are the SSoT. Delete the `**SSoT**:` line.

**With `docs.lineup: layered`**, the "Errors" table of an endpoint lists every response code the operation can return (including success) and
its HTTP status ([Response code system](../guides/response-codes.md)). Write the conditions for the codes in each feature's `API_DESIGN.md`.

**Do not include**:

- The **processing algorithm** of each operation (how it aggregates or calculates) → each feature's `TECH_DESIGN.md` (Logic design)
- Client-side error handling policy → each feature's `TECH_DESIGN.md` (Error handling)
- Definitions of data structures → [`TABLE_DEFINITION.md`](./table-definition-common.md)

## Template structure

````markdown
# [Service name] API specification

> Each feature's `TECH_DESIGN.md` refers to this document.
> **SSoT**: `[path to the OpenAPI / schema definitions]` (if held in contract code. Otherwise delete this line, and this document is the SSoT)
> Processing algorithms go in each feature's `TECH_DESIGN.md` (Logic design).
>
> **Last updated**: [yyyy-mm-dd] / **Base URL**: [https://example.com/api] / **Authentication**: [Bearer / Cookie, etc.]

## Common specification

- **Authentication**: [authentication method common to all endpoints]
- **Common error format**:

  ```json
  { "code": "ERROR_CODE", "message": "User-facing message" }
  ```

- **Common error codes**:

  | Code | HTTP | Meaning |
  | --- | --- | --- |
  | `UNAUTHORIZED` | 401 | Not authenticated |
  | `FORBIDDEN` | 403 | No permission |
  | `VALIDATION_ERROR` | 422 | Input validation error |

---

## [Resource / feature group name]

### POST /api/[resource]   — [Summary of the operation]

[What this endpoint does, in one line]

**Parameters (path / query)**

| Name | In | Type | Required | Description |
| --- | --- | --- | --- | --- |
| [id] | path | string | ✓ | ... |
| [page] | query | integer | – | ... |

**Request body**

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| [email] | string | ✓ | Email format, up to 255 characters |

**Response (200 / 201)**

| Field | Type | Description |
| --- | --- | --- |
| [user] | object | The created user (→ `TABLE_DEFINITION.md#users`) |

**Errors**

| Code | HTTP | Condition |
| --- | --- | --- |
| `EMAIL_ALREADY_EXISTS` | 409 | Duplicate email |
| `VALIDATION_ERROR` | 422 | Input validation error |

### GET /api/[resource]/{id}   — [Summary of the operation]

(Repeat in the same format)

Template version: 1.2
````

## Writing criteria

- Write field types as logical types (`string` / `integer` / `boolean` / `object` / `array` / `ISO8601`, etc.).
- For the entity (resource) in a response, link to the relevant table in `TABLE_DEFINITION.md` to avoid defining it twice.
- Gather errors in "Common error codes" and write only endpoint-specific ones in each operation's "Errors" table.

## What not to write here (division of responsibility)

- Processing algorithms, aggregation logic → each feature's `TECH_DESIGN.md` (Logic design)
- Client error UX (retry / toast, etc.) → each feature's `TECH_DESIGN.md` (Error handling)
- Data structures → `TABLE_DEFINITION.md`
- History, background, version (SSoT principle)

## Template history

The version in the latest row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Started version management (the content at this point is 1.0) | Add "Template version: 1.0" at the end of the document |
| 1.1 | Added the `**SSoT**:` line at the top (when the API contract is held in OpenAPI or schema definitions, write its location and generate the listings from the code) | If OpenAPI or schema definitions are the SSoT, add the `**SSoT**:` line at the top. If this document is the SSoT, do nothing (only change the version notation to 1.1) |
| 1.2 | Changed the HTTP status of `VALIDATION_ERROR` in the examples to 422 to match the default common codes (`guides/response-codes.md` §4) | If you copied the 400 from the examples, set it to the status your API actually returns. The implementation does not need to change |

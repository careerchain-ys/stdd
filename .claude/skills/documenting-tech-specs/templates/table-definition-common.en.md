# TABLE_DEFINITION.md template (common)

**Purpose**: Gather all table definitions of the project (referred to by implementation, DB design and QA). The SSoT of the data shape is either this document or the contract code whose location this document gives, not both. Each feature's `TECH_DESIGN.md` **refers to** this document and does not redefine tables or columns.

**Location**: `docs/common/TABLE_DEFINITION.md` (follows `docs.layout.common_table_definition` in `.stdd.config.yml`)

## Chapter outline

- Express each table as a "card (heading + column table)".
- Use four columns: **`Column / Data type / NULL / Description`**. Mark the primary key with `🔑`.
- **Do not include an ER diagram** (when a relation is needed, write "FK → <table>.<column>" in the column's description).
- When there are many tables, group them under domain group headings (`# Users`, etc.).

**Where the SSoT is** (→ methodology §3.5):

- If the data shape is held in contract code (schema, migrations, type definitions), write its path on the `**SSoT**:` line at the top and generate the listings in this document from the code. Do not copy them by hand.
  Commit the generated document and detect drift from the code in the project's CI. `trace-audit.sh` reports it as a gap when the file named on the `**SSoT**:` line does not exist.
- If there is no contract code (including the stage where the data shape is decided before the code), the listings in this document are the SSoT. Delete the `**SSoT**:` line.

**Do not include**:

- Details of DB metadata such as indexes / RLS / triggers → if needed, each feature's `TECH_DESIGN.md` (Logic design / Non-functional requirements)
- Logic design such as aggregation and transformation → each feature's `TECH_DESIGN.md` (Logic design)
- Implementation progress, history (as the SSoT, keep only the current schema)

## Using certainty markers

- For columns and types you are not certain about, place a **"To confirm" marker** paired with a hypothesis in the description (`⚠️To confirm (hypothesis: ... / confirm: ...)`). Remove it once the user has settled whether it is right. For the SSoT of the syntax, see [documenting-requirements SKILL, "To confirm" marker](../../documenting-requirements/SKILL.md).

## Template structure

````markdown
# [Service name] table definitions

> Each feature's `TECH_DESIGN.md` refers to this document.
> **SSoT**: `[path to the schema / migrations]` (if held in contract code. Otherwise delete this line, and this document is the SSoT)
>
> **Last updated**: [yyyy-mm-dd]

## Design policy

- **Primary key**: [UUID / sequential number, etc.]
- **Deletion policy**: [logical / physical deletion, column used to decide (e.g. active when `deleted_at IS NULL`)]
- **Timestamps**: [policy for `created_at` / `updated_at`]
- **Naming rules**: [naming rules for tables / columns]

---

## [Domain group name (e.g. Users)]

### users   (PK: user_id, N columns)

| Column | Data type | NULL | Description |
| --- | --- | --- | --- |
| 🔑 user_id | UUID | NOT NULL | User ID |
| email | VARCHAR(255) | Nullable | Email address |
| referred_by | UUID | Nullable | ID of the referring user (FK → users.user_id) |
| status | INTEGER | Nullable | Status category |
| last_login_at | TIMESTAMP | Nullable | Last login date and time (latest only, no history) |
| created_at | TIMESTAMP | NOT NULL | Registration date and time |
| updated_at | TIMESTAMP | Nullable | Update date and time |
| deleted_at | TIMESTAMP | Nullable | Logical deletion date and time (NULL means an active record) |

### [Next table]   (PK: [pk], N columns)

| Column | Data type | NULL | Description |
| --- | --- | --- | --- |
| 🔑 [col] | [type] | NOT NULL | ... |
| [col] | [type] | Nullable | ... |

Template version: 1.1
````

## Writing criteria

- **Write types as the DB's logical types** (`UUID` / `VARCHAR(255)` / `INTEGER` / `TIMESTAMP` / `BOOLEAN` / `JSONB`, etc.). Do not bring in language-specific types (TS types, etc.) (→ the feature's TECH_DESIGN).
- **Use only two values in the NULL column: `NOT NULL` / `Nullable`.**
- State an FK explicitly in the description as `FK → <table>.<column>` (in place of an ER diagram).
- If the existing DB has a column with the same name, treat that as correct; if not, treat it as an addition and note "New" in the description.

## What not to write here (division of responsibility)

- Aggregation, transformation, domain logic → each feature's `TECH_DESIGN.md` (Logic design)
- Mapping to screen items → each feature's `TECH_DESIGN.md` (Screen items)
- Details such as indexes / RLS / triggers → the feature's `TECH_DESIGN.md` as needed
- History, background, version (SSoT principle)

## Template history

The version in the latest row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Started version management (the content at this point is 1.0) | Add "Template version: 1.0" at the end of the document |
| 1.1 | Added the `**SSoT**:` line at the top (when the data shape is held in contract code, write its location and generate the listings from the code) | If the schema or migrations are the SSoT, replace "... is the source of truth and this document follows it" at the top with the `**SSoT**:` line. If this document is the SSoT, delete that sentence |

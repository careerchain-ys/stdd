---
name: documenting-tech-specs
description: |-
  Templates and guidelines for technical specs (tech_specs). Covers a feature's technical design and test design (TECH_DESIGN / TEST_PLAN when `docs.lineup` is single; API_DESIGN / SCREEN_DESIGN / API_TEST_DESIGN / SCREEN_TEST_DESIGN / TEST_DESIGN when it is layered) and the common-level ARCHITECTURE / TABLE_DEFINITION / API_SPEC / DESIGN. The SSoT for technical design (How). For requirements use documenting-requirements.
when_to_use: |-
  When working on technical specs: "technical design", "API design", "screen design", "test design", "test strategy", "response codes", "screen items", "TECH_DESIGN", "ARCHITECTURE", "table definition", "API specification", "DESIGN.md", 「技術設計」「API 設計」「画面設計」「テスト設計」「テスト戦略」「レスポンスコード」「画面項目定義」「テーブル定義」「API 仕様」. For business, functional and non-functional requirements use documenting-requirements.
allowed-tools: Read, Write, Edit, Glob, Grep
---

# Writing technical specs (tech_specs)

Create and update the technical design documents (collectively **technical specs / tech_specs**) following the STDD (Spec and Test Driven Development) methodology.
The thinking behind the lineup is in [`spec-lineup.md`](../../../packages/core/docs/spec-lineup.md) of the methodology.

> **Prerequisite**: Technical design assumes that REQUIREMENTS.md (the requirements) is settled. To write requirements, use the [documenting-requirements Skill](../documenting-requirements/SKILL.md). **The SSoT for the SSoT principle and the "To confirm" marker is also in documenting-requirements**, so this skill follows it too (see "SSoT principle and "To confirm" marker" below).

## Quick Start

Before you start writing, go through [guides/writing-procedure.md](guides/writing-procedure.md) (prerequisites, what to read, append or create, what not to write, writing order for each lineup).

### 1. Check the lineup

The lineup of a feature's technical specs is set by `docs.lineup` in `.stdd.config.yml` (`single` if omitted). Locations follow `docs.layout.*`.

| `docs.lineup` | Technical specs of a feature | Template |
| --- | --- | --- |
| `single` | `TECH_DESIGN.md` (technical design) / `TEST_PLAN.md` (test strategy) | [tech-design](templates/tech-design.md) / [test-plan](templates/test-plan.md) |
| `layered` | Backend: `API_DESIGN.md` / `API_TEST_DESIGN.md` | [api-design](templates/api-design.md) / [api-test-design](templates/api-test-design.md) |
| | Frontend: `SCREEN_DESIGN.md` / `SCREEN_TEST_DESIGN.md` | [screen-design](templates/screen-design.md) / [screen-test-design](templates/screen-test-design.md) |
| | Test coverage of the whole feature: `TEST_DESIGN.md` | [test-design](templates/test-design.md) |

- In `layered`, do not create the 2 API documents for a feature without an API, or the 2 screen documents for a feature without screens.
- Each template has notation rules, a writing criteria checklist, what not to write (division of responsibility with other documents) and a template history.
  At the end of a document you write, leave the version of the template it is based on (`Template version: X.Y`, or `テンプレート版: X.Y` in Japanese documents).
- Chapter names and table column names default to [references/doc-structure.json](references/doc-structure.json) and can be overridden with `docs.structure`.
  The checks identify chapters and tables by these names, so do not add numbered chapters that are not in the template or reword column names.
- In a lineup with an API, follow the [response code system](guides/response-codes.md) (bands, one code per branch, common codes; can be overridden with `response_codes`).

### 2. Create the technical specs of a new feature

Assuming REQUIREMENTS.md (the requirements) is settled, write in the order given for each lineup in [writing-procedure.md §6](guides/writing-procedure.md).

- **Carry the traceability IDs through**: put the requirement IDs (`UC-<feature>-NN`) in the design documents (TECH_DESIGN §1.1 / the basic information tables of API_DESIGN and SCREEN_DESIGN) and
  the test plan (TEST_PLAN / TEST_DESIGN), and declare other process flows `FL-<feature>-NN` in the design document (TECH_DESIGN §4.2 / API_DESIGN chapter 4).
  Detect gaps mechanically with `bash .claude/hooks/trace-audit.sh`.
- **Refer to** `TABLE_DEFINITION.md` in common for data structures and `API_SPEC.md` in common for API shapes (do not redefine them).
  When a new table / API arises, update common and refer to it from the feature.

### 3. Create the common-level technical documents

```
docs/common/ARCHITECTURE.md / TABLE_DEFINITION.md / API_SPEC.md / DESIGN.md
```

- **ARCHITECTURE.md**: System overview (structure / stack / integration / security / infrastructure). Does not hold the data model or APIs. [Template](templates/architecture-common.md)
- **TABLE_DEFINITION.md**: SSoT for all table definitions (card format, no ER diagram). Features refer to it. [Template](templates/table-definition-common.md)
- **API_SPEC.md**: SSoT for the API contract (shape) (OpenAPI-style Markdown). Features refer to it. [Template](templates/api-spec-common.md)
- **DESIGN.md** (optional): Design standards. [Template](templates/design-common.md)

To create common technical specs from an existing implementation, see the `reverse-engineering-common-spec` skill.

### 4. Update the technical specs of an existing feature

1. Read the corresponding technical specs and identify every document the change reaches (in `layered`, when you change a design document, also look at its paired test design and TEST_DESIGN)
2. Update them according to the change (reflect table and API changes in TABLE_DEFINITION / API_SPEC in common)
3. If a document is based on an old template version, bring it up to the new version with the steps in the template history

## Two-level structure of Specs (common / feature)

| Level     | Technical documents | Example location |
| ----------- | --- | --- |
| **common**  | `ARCHITECTURE.md` / `TABLE_DEFINITION.md` / `API_SPEC.md` / `DESIGN.md` (optional) | `docs/common/` |
| **feature** | As in the lineup table above | `docs/<app>/<feature>/` |

- A feature's technical specs **assume and refer to** the common level (system structure, table definitions, API specification). **Do not redefine table or API shapes in a feature.**
- Determine the location by applying the target app's `app` (`apps[].id`) and `feature_path` to `docs.layout.*` in `.stdd.config.yml`.

## SSoT principle and "To confirm" marker (highest priority)

⚠️ **A Spec document is a Single Source of Truth (SSoT) that describes only the current, latest specification.** Do not write any history, background, issues in progress or "this change" in it.

Violations that are especially common in technical design documents:

- In test strategy tables, wording that hints that things were separate before and are combined now, such as `✅ (merged into update)`, `consolidated into 2 cases`, `combined into 1 test`
- In logic and design decisions, `Before the change / After the change`, `Was ... but changed to ...`, `Design added this time`, etc.

Always describe **only the facts of the current structure**. Write the reason for a design decision as the reason for **adopting this structure**, not the reason for the change itself.
The `Template version: X.Y` line at the end is not history; it declares the format the document follows.

> **The SSoT for the full definition of the SSoT principle and the "To confirm" marker (Self-check, violations, marker syntax) is [documenting-requirements SKILL, "SSoT principle" and "To confirm" marker](../documenting-requirements/SKILL.md)**. Apply the same rules and the same Self-check to technical design. For detailed violations, see [STDD violations and countermeasures](../documenting-requirements/guides/stdd-violations.md).

## What not to write (common to all documents)

- Implementation examples and code examples (implementations of functions or methods). Pseudocode, type interfaces and formulas are allowed (API_DESIGN in `layered` uses steps and formulas)
- Table and column definitions (→ common `TABLE_DEFINITION.md`) / API shapes (→ common `API_SPEC.md`)
- Business, functional and non-functional requirements (→ REQUIREMENTS.md)
- File structure and implementation order (→ PLAN document)

For the division of responsibility per document, follow "What not to write here" in each template.

## Priority and test strategy

The test strategy follows the Priority (P0/P1/P2) in REQUIREMENTS. The source of truth for the test levels each Priority requires (P0 is E2E required + Integration, etc.) is [documenting-requirements "Priority guidelines"](../documenting-requirements/SKILL.md).

## Next steps

Once the technical specs have been written and reviewed (including human review):

1. **Create the PLAN document** → [documenting-plans Skill](../documenting-plans/SKILL.md) (if `docs.layout.plan` is set)
2. Proceed with test creation and implementation

## When NOT to Use This Skill

- **Requirements only**: business, functional and non-functional requirements, use cases → documenting-requirements
- **Simple bug fixes / refactoring**: when the technical design (externally visible behavior) does not change
- **Adding tests only**: adding tests based on the existing specification (but do update the test plan rows and test references)

## Checklist

Go through the "Writing criteria checklist" of each template. In addition, check the following.

```
□ Every use case in REQUIREMENTS appears by ID in both the design documents and the test plan (no gaps in trace-audit)
□ Chapter names and table column names match the template (no numbered chapters added that are not in the template)
□ Table and API shapes are not redefined (refer to TABLE_DEFINITION / API_SPEC in common)
□ The document ends with "Template version: X.Y"
□ No history of changes is written (the Self-check passes)
```

### When updating the common level (table definitions / API specification)

```
□ TABLE_DEFINITION.md: new/changed tables are written in card format (logical types; FKs in the description column)
□ API_SPEC.md: new/changed endpoints are written (link to TABLE_DEFINITION for response entities)
□ Consistency with the technical specs of the features that refer to them is confirmed
```

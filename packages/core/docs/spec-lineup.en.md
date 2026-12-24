<!-- translation-of: spec-lineup.md sha256:a544db32f7d9eda1d02984a8e63671879c4833b3537e4834f101df825d7360ce -->
> This is a translation. The Japanese original is [spec-lineup.md](./spec-lineup.md).

# Lineup and chapter outline of the design documents

A chapter of the STDD methodology ([`stdd-methodology.md`](stdd-methodology.en.md)). It defines which documents the feature-level technical specs are split into (the lineup) and
how the chapters, tables and row IDs of each document are decided. The templates are in `templates/` of the `documenting-tech-specs` skill.

## 1. Purpose

When you introduce STDD to a new project, the most laborious part is creating a set of design documents and a chapter outline that suit the project.
STDD provides two structures that you can start writing in as they are, and lets you choose with `docs.lineup` in `.stdd.config.yml`.

## 2. The two structures

| `docs.lineup` | Technical specs of a feature | Suited to |
| --- | --- | --- |
| `single` (when omitted) | `TECH_DESIGN.md` (technical design), `TEST_PLAN.md` (test strategy) | Small applications; setups where the same person writes the screen and the API at the same time |
| `layered` (default for new introductions) | `API_DESIGN.md`, `API_TEST_DESIGN.md` (backend), `SCREEN_DESIGN.md`, `SCREEN_TEST_DESIGN.md` (frontend), `TEST_DESIGN.md` (test coverage of the whole feature) | Setups where screens and APIs are separate, and the test environment and review aspects differ per layer |

- The settings template that `stdd init` creates uses `layered`. Settings without `docs.lineup` are treated as `single`, so projects that have already introduced STDD keep working with their current structure.
- In `layered`, a feature without an API does not create the 2 API documents, and a feature without screens does not create the 2 screen documents.
- The requirements (`REQUIREMENTS.md`) and the common level (`ARCHITECTURE.md` / `TABLE_DEFINITION.md` / `API_SPEC.md` / `DESIGN.md`) are the same in both structures.
- The plan document (PLAN) is optional in both structures (it is created only when `docs.layout.plan` is set).

## 3. Division of responsibility between the layered documents

| Document | Contains | Does not contain |
| --- | --- | --- |
| `API_DESIGN.md` | A basic information table per operation (API, kind, use cases, authorization, idempotency, concurrency control, transaction, side effects), response codes and their conditions, the procedure (order of the checks), the response specification (sort order of lists, paging, behavior with 0 results), state transitions, how the business rules are realized, other process flows | The shape of the API (paths and schemas; in `API_SPEC.md` at the common level), screen behavior |
| `SCREEN_DESIGN.md` | Screen items, options and action buttons with IDs, the 3 tables of UI logic (validation, events, response handling), the text and state catalog | The conditions of the codes, the evaluation of business rules |
| `API_TEST_DESIGN.md` | Coverage of each row of API_DESIGN (codes per operation, transitions, business rules, other process flows) | What covers the use cases and acceptance criteria |
| `SCREEN_TEST_DESIGN.md` | Coverage of each row of SCREEN_DESIGN (items with conditions, validation, events, response handling) | Same as above |
| `TEST_DESIGN.md` | What covers each use case and acceptance criterion, the steps of the E2E scenarios, coverage of cross-feature rules, what is not tested | Coverage of each row per layer |

Separating the API and the screen lets you write "how the screen handles the codes the API returns" as a reference between documents. The response handling in the screen design
has rows that handle every code returned by the operations it calls. The code system is defined so that this can be cross-checked mechanically (§5).

## 4. Row IDs

| Document | ID | Meaning |
| --- | --- | --- |
| `REQUIREMENTS.md` | `UC-<feature>-NN` / `BR-<feature>-NN` | Use case / business rule |
| `API_DESIGN.md` | `TR-NN` / `FL-<feature>-NN` | State transition row / other process flow |
| `SCREEN_DESIGN.md` | `UI-<feature>-NN` / `I-NN` `S-NN` `B-NN` / `VA-NN` `EV-NN` `RS-NN` | Screen / item, option, button / validation, event, response handling row |
| `API_TEST_DESIGN.md` / `SCREEN_TEST_DESIGN.md` | `AT-NN` / `ST-NN` | Test design row |
| All | Response code (such as `ORD-1001`) | Branch of a response |

- Design documents assign the IDs, and test designs refer to them. Do not write test information in design documents.
- Row IDs are sequential within a document. Do not renumber when you delete a row, because references and test names would break.
- `trace-audit.sh` follows `UC` and `FL` in the order requirements → design → test plan → tests → implementation. It reads the file names of the design documents and test plans from `docs.layout`.
- In `layered`, `trace-audit.sh` cross-checks the tables of the design documents by these row IDs and response codes ([`id-chain.md`](id-chain.en.md)).

## 5. Response code system

In a structure with an API, give a code to each branch of a response (`documenting-tech-specs/guides/response-codes.md`).

- **Band**: `0` is success, `1` is a rejection the user can recover from by correcting the input, and `9` is an abnormal condition that the user's actions cannot recover from.
- **Granularity**: 1 code per branch that ends by returning a response. Success is also split by each kind of result that the caller should distinguish (such as a list with 0 results).
- **Common codes**: serial numbers `800`–`999` are reserved for common codes, and their default screen behavior is defined.

The meaning of the bands and the granularity are fixed as STDD defaults. How feature prefixes are assigned and the list of common codes differ by project, so they can be overridden with `response_codes`.

## 6. Chapter names, column names and language

- File names are always in English (such as `API_DESIGN.md`).
- Chapter names, table column names, table row names and row ID prefixes are defined per language (`ja` / `en`) in `documenting-tech-specs/references/doc-structure.json`.
  The keys are language-independent identifiers, and the check scripts use these keys to identify chapters and tables.
- To change a name in a project, write it in `docs.structure` in `.stdd.config.yml`. The checks read the settings first and use the default name if there is none.
- The templates have a Japanese version and an English version (`<name>.en.md`). `stdd init` installs the version for `project.language` under the name without the suffix.

## 7. Template versions

- Each template has notation rules, a writing criteria checklist, what not to write (division of responsibility with other documents) and a history.
- A written document declares at the end the version of the template it is based on (`Template version: X.Y`). When you change a template, raise its version and
  write in the history how to fix documents that have already been created. This lets you find which documents to fix from the version declaration.

## 8. Who writes and who reviews

- The main session writes every document using the `documenting-tech-specs` skill ([`skill-and-agent.md`](skill-and-agent.en.md) §3).
  In `layered`, write in the order `API_DESIGN.md` → `SCREEN_DESIGN.md` → per-layer test designs → `TEST_DESIGN.md`.
- `tech-specs-reviewer` does the review. Do not split the reviewer definition per document; launch it in parallel for each pair of a design document and its test design
  (the API pair, the screen pair, and the pair of `TEST_DESIGN.md` and the requirements). There are two reasons.
  - Agents are added only where running in a separate context is meaningful in itself (`skill-and-agent.en.md` §4). For parallel reviews per review aspect,
    passing the target and the review aspect to the same definition is enough (§2 of the same document).
  - A design document and its test design must be compared side by side to see whether the rows correspond 1:1. Passing them as a pair lets one review check this.

## 9. Mapping of disciplines to automation

| Discipline | How it is checked | What is not automated, and why |
| --- | --- | --- |
| The chapter names, column names and version declaration of the templates match the structure definition | The test `node --test test/doc-structure.test.mjs` | — |
| `layered` settings have `test_design` and a design document for the API or the screen with its paired test design | JSON Schema of the settings (conditions on `docs.lineup`) | — |
| Every use case appears in a design document and a test plan, and every flow appears in a test plan | `trace-audit.sh` (identifies design documents and test plans by the file names in `docs.layout`) | — |
| The rows of a design document and its test design correspond 1:1. The screen handles every code | Table cross-check in `trace-audit.sh` ([`id-chain.md`](id-chain.en.md) §3.2) | `tech-specs-reviewer` judges whether the content itself is right |
| The chapter and column names of a written document follow the template, and the version is at the end | `trace-audit.sh` for the chapters and columns the cross-check uses (fails if they are not found) | `tech-specs-reviewer` checks the chapters the cross-check does not use and the version declaration |

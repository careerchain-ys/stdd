# Kinds of change and the documents that often change

A guide used in §3 of `revising-specs`. `spec-propagation.sh targets` produces the candidate documents to revise from the dependencies.
These tables show which of the candidates often change and a guide to the review strength. Even for a change that fits no row, the step of checking the candidates one by one stays the same.

The source of truth for the division of responsibility between documents and for row IDs is the templates (`templates/` of `documenting-tech-specs`) and `references/doc-structure.json`.

## 1. Changes that start from the requirements

| Kind of change | Documents that often change in `single` | Documents that often change in `layered` | Guide to review strength |
| --- | --- | --- | --- |
| Wording / formatting (meaning unchanged) | Requirements only | Requirements only | Automated checks only |
| Change in the meaning of an acceptance criterion | The relevant part of `TECH_DESIGN.md`, coverage in `TEST_PLAN.md` | The design documents with search hits (`API_DESIGN.md` / `SCREEN_DESIGN.md`), the per-layer test designs, the coverage rows of `TEST_DESIGN.md` | Per document for the requirements, once together for the rest |
| Adding an acceptance criterion | Same as above, plus add rows to `TEST_PLAN.md` | Same as above, plus add rows to `TEST_DESIGN.md` and decide which layer covers it | Per document for the requirements, once together for the rest |
| Change in the behavior of a use case (steps, actor, Priority) | `TECH_DESIGN.md`, `TEST_PLAN.md` (a Priority change changes the test level) | The design documents with search hits, the E2E scenario steps and coverage levels in `TEST_DESIGN.md` | Per document for the requirements, once together for the rest |
| Adding a use case | All documents | Decide the layers by the content. For a use case without screens, do not create the 2 screen documents. If API operations are added, also `API_SPEC.md` in common | Per document for the requirements, once together for the rest |
| Deleting an acceptance criterion or use case | Remove the places that refer to the ID | Remove the places that refer to the ID (the "Use cases" row in the design documents, coverage rows in the test designs) | Per document for the requirements. If only references are removed, automated checks only for the rest |
| Adding or changing a business rule (`BR`) | Logic design in `TECH_DESIGN.md` | How the business rule is realized in `API_DESIGN.md`, and `API_TEST_DESIGN.md`. If the screen makes the same check, validation in `SCREEN_DESIGN.md` | Per document for the requirements, once together for the rest |

- Leave the number of a deleted ID unused and do not renumber. Renumbering makes existing references and test names point to a different requirement.
- Before deleting an ID, check with `spec-propagation.sh search` that no other acceptance criterion or business rule assumes it.
- Even after an acceptance criterion is deleted, its ID may remain in the implementation or tests. Search the test and implementation directories too with `--also`.

## 2. Changes that start from a technical spec

| Kind of change | Starting point | Documents that often change | Guide to review strength |
| --- | --- | --- | --- |
| Adding a response code (`layered`) | `API_DESIGN.md` | Condition → response handling in **every** `SCREEN_DESIGN.md` that calls the operation → per-layer test designs | Once together |
| Changing the meaning of a response code (`layered`) | `API_DESIGN.md` | By default, add a new code and stop using the old one (callers do not need to follow). If you change the meaning itself, treat it as a breaking change and revise every screen that calls it | Per document (when the meaning changes) |
| Deleting a response code (`layered`) | `API_DESIGN.md` | Remove the references from screens and test designs, and delete the code after there are 0 references. Do not reuse the number | Once together |
| Only the display, text, items or transitions of a screen | `SCREEN_DESIGN.md` (in `single`, the screen items of `TECH_DESIGN.md`) | `SCREEN_TEST_DESIGN.md` (in `single`, `TEST_PLAN.md`). APIs and tables do not change | Once together |
| Changing the shape of a table or API | `TABLE_DEFINITION.md` / `API_SPEC.md` in common | The design documents that use the shape (`TECH_DESIGN.md` in `single`; in `layered`, `API_DESIGN.md` and the `SCREEN_DESIGN.md` that receives the API shape) | Per document if it breaks compatibility (user's approval before starting) |
| Changing a cross-cutting rule in common (common requirements, `ARCHITECTURE.md`, `DESIGN.md`) | The common document | The documents of every feature that touches the rule. Search by ID; for a discipline without an ID, search by its words; for a discipline confined to a layer, go through the documents of that layer in order | Once together |

- When a cross-cutting rule changes, keep the feature documents you cannot finish revising in the same work in the `recording-dev-feedback` notes, and file them later.
- For a change that touches authorization or visibility, make the design documents of both the API and the screens candidates, and give the reviewer all documents that state the same rule together.
  If you give only one layer, inconsistencies between layers are not found.

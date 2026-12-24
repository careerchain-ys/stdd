# Checks before writing technical specs

Checks to make before you start creating or updating a feature's technical specs or the common technical documents. For the lineup (`docs.lineup`) and the SSoT principle, follow [SKILL.md](../SKILL.md).

## 1. Prerequisites

The target feature's REQUIREMENTS.md is settled (it has passed review and the user's confirmation). If it is not, do not start technical design; go back to the requirements.
Map every use case and acceptance criterion in REQUIREMENTS.md to somewhere in the technical design and test strategy.

## 2. What to read

- `docs.lineup`, `docs.layout`, `docs.structure` and `response_codes` in `.stdd.config.yml`
- The target feature's REQUIREMENTS.md (all use cases, acceptance criteria, business rules, non-functional requirements)
- The templates of the documents you will write (outline, notation rules, checklist), and the same kind of document for similar features
- ARCHITECTURE.md / TABLE_DEFINITION.md / API_SPEC.md / DESIGN.md in common
- Related existing code (domain layer, screen components, database schema definitions)
- `AGENTS.md` / `CLAUDE.md` / `.claude/docs/coding-conventions.md` (if they exist)
- For stack-specific design knowledge, the skills of the plugins listed under `plugins` in `.stdd.config.yml`

## 3. Append or create

If the target document already exists, read it and decide whether to append or create. Bring a document based on an old template version up to the new version with the steps in the template history before appending. When appending, do not delete existing content, keep the structure and format,
and do not duplicate section numbers. When unsure, ask the user.

## 4. What not to write

- Implementation examples and code examples (code blocks of type definitions and interfaces, and pseudocode in the logic design, are allowed)
- File structure and implementation order (write them in the PLAN)
- "Already implemented" / "newly added" classifications, checkboxes
- The business, functional and non-functional requirements themselves (write them in REQUIREMENTS.md)
- Redefinitions of tables or APIs in a feature (refer to TABLE_DEFINITION.md / API_SPEC.md in common)

Common violations of the SSoT principle in technical design are wording in the test strategy that hints at an earlier form, such as "merged into ..." or "consolidated into ...", and
"was ... but changed to ..." in design decisions. Write the reason for a design decision as "the reason for adopting this structure".

## 5. After writing

- Go through the checklists of the template and SKILL.md. Check for ID gaps with `bash .claude/hooks/trace-audit.sh`.
- When used from auto-implement, move on to the review by `tech-specs-reviewer` ([phases.md](../../auto-implement/references/phases.md) Phase 1b).

## 6. Writing order for each lineup

Write in an order where later documents refer to rows of earlier ones.

- **`single`**: TECH_DESIGN.md → TEST_PLAN.md.
- **`layered`**:
  1. `API_DESIGN.md`. The codes the screens receive are decided here, so write it before the screens. Add new API shapes to `API_SPEC.md` in common.
  2. `SCREEN_DESIGN.md`. In 3.3, handle every code returned by the operations it calls.
  3. `API_TEST_DESIGN.md` and `SCREEN_TEST_DESIGN.md`. List the rows of the paired design document one by one.
  4. `TEST_DESIGN.md`. Write what covers every use case and acceptance criterion, using the row IDs of the per-layer test designs.

In `layered`, when you later fix a design document, fix the rows of the paired test design and TEST_DESIGN in the same change.
